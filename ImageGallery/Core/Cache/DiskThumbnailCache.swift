import AppKit
import CryptoKit
import Foundation
import os

/// Versioned, size-bucketed thumbnail cache stored in the user's Caches folder.
/// The cache is disposable: failures are treated as misses and corrupt entries
/// are removed automatically.
///
/// The directory version changes whenever the bytes a rendition would contain
/// change for the same file and pixel size. v3 typesets Markdown with the
/// viewer's block renderer; v2 entries are Quick Look sheets and would keep
/// winning over the same-source page.
// Sync discipline: trim stats live under OSAllocatedUnfairLock; cover writes are serialized on the utility mediaWriter queue and never touch actor-isolated state.
nonisolated final class DiskThumbnailCache: @unchecked Sendable {
    static let shared = DiskThumbnailCache(
        rootDirectory: AppRuntimeEnvironment.storageRoot()?
            .appendingPathComponent("Caches/Thumbnails/v3", isDirectory: true)
    )

    struct Metrics: Sendable, Equatable {
        let hits: Int
        let misses: Int
        let writes: Int
        let trimmedBytes: Int
    }

    struct StorageStatus: Sendable, Equatable {
        let usedBytes: Int
        let limitBytes: Int

        var utilization: Double {
            guard limitBytes > 0 else { return 0 }
            return Double(usedBytes) / Double(limitBytes)
        }
    }

    private struct TrimState {
        var writesSinceTrim = 0
        var lastTrimDate = Date()
        var isTrimming = false
    }

    private struct Stats {
        var hits = 0
        var misses = 0
        var writes = 0
        var trimmedBytes = 0
    }

    // Never queue an unbounded number of full bitmaps when scrolling. A
    // dropped write leaves the memory cache and the visible cell intact.
    private let mediaWriter = DispatchQueue(label: "ImageGallery.mediaCovers", qos: .utility)
    private let mediaSlots = CoverWriteSlots()

    // The main actor can submit a cover while the utility queue is encoding
    // another. Skip persistence immediately on contention or saturation.
    struct CoverWriteSlots: Sendable {
        private let available = OSAllocatedUnfairLock(initialState: 4)

        func tryReserve() -> Bool {
            available.withLockIfAvailable { remaining in
                guard remaining > 0 else { return false }
                remaining -= 1
                return true
            } ?? false
        }

        func release() {
            available.withLock { $0 += 1 }
        }
    }

    func storeCover(_ frame: CGImage, for url: URL, tier: CGFloat, revision: LocalFileRevision?) {
        guard let revision, ThumbnailPixelTiers.isDiskCacheable(tier),
            mediaSlots.tryReserve()
        else { return }
        mediaWriter.async { [self] in
            defer { mediaSlots.release() }
            autoreleasepool {
                let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
                store(image, for: url, maxPixelSize: tier, expected: revision)
            }
        }
    }

    private let rootDirectory: URL
    private let trimState = OSAllocatedUnfairLock(initialState: TrimState())
    private let stats = OSAllocatedUnfairLock(initialState: Stats())
    private let fileManager: FileManager
    private let byteLimit: Int
    private let trimWriteInterval = 50
    private let trimTimeInterval: TimeInterval = 30

    init(
        rootDirectory: URL? = nil,
        fileManager: FileManager = .default,
        byteLimit: Int = 2 * 1024 * 1024 * 1024
    ) {
        self.fileManager = fileManager
        self.byteLimit = byteLimit
        let caches =
            fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.rootDirectory =
            rootDirectory
            ?? caches.appendingPathComponent("ImageGallery/Thumbnails/v3", isDirectory: true)
        try? fileManager.createDirectory(at: self.rootDirectory, withIntermediateDirectories: true)
    }

    func loadCover(for url: URL, tier: CGFloat) async -> NSImage? {
        guard !Task.isCancelled else { return nil }
        return image(for: url, maxPixelSize: tier)
    }

    func image(for sourceURL: URL, maxPixelSize: CGFloat) -> NSImage? {
        guard ThumbnailPixelTiers.isDiskCacheable(maxPixelSize) else { return nil }
        let signpost = PerformanceSignposts.beginDiskThumbnailRead()
        defer { PerformanceSignposts.endDiskThumbnailRead(signpost) }
        let url = cacheURL(for: sourceURL, maxPixelSize: maxPixelSize)
        guard let image = NSImage(contentsOf: url) else {
            stats.withLock { $0.misses += 1 }
            try? fileManager.removeItem(at: url)
            return nil
        }
        stats.withLock { $0.hits += 1 }
        try? fileManager.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return image
    }

    func store(_ image: NSImage, for sourceURL: URL, maxPixelSize: CGFloat, expected: LocalFileRevision? = nil) {
        guard ThumbnailPixelTiers.isDiskCacheable(maxPixelSize) else { return }
        let signpost = PerformanceSignposts.beginDiskThumbnailWrite()
        defer { PerformanceSignposts.endDiskThumbnailWrite(signpost) }
        // ImageIO thumbnails already have a bitmap. Avoid an uncompressed
        // TIFF round trip and release temporary encoder buffers per write.
        let url = cacheURL(for: sourceURL, maxPixelSize: maxPixelSize)
        // Resolve the key before checking the version. A late write can
        // only target the old key, never a file replaced during encoding.
        if let expected, LocalFileRevision(sourceURL) != expected { return }
        let encoded = autoreleasepool { () -> Data? in
            if image.representations.count == 1,
                let bitmap = image.representations.first as? NSBitmapImageRep,
                let data = bitmap.representation(using: .png, properties: [:])
            {
                return data
            }
            // Preserve AppKit's representation choice for multi-resolution images.
            guard let tiff = image.tiffRepresentation else { return nil }
            return NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        }
        guard let data = encoded else { return }
        do {
            try fileManager.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
            stats.withLock { $0.writes += 1 }
            trimIfNeededThrottled()
        } catch {
            Logger.imageIO.warning(
                "Disk thumbnail cache write failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    func invalidate(sourceURL: URL) {
        let prefix = sourceKey(sourceURL)
        guard
            let enumerator = fileManager.enumerator(
                at: rootDirectory,
                includingPropertiesForKeys: nil
            )
        else { return }
        for case let url as URL in enumerator where url.lastPathComponent.hasPrefix(prefix) {
            try? fileManager.removeItem(at: url)
        }
    }

    func clear() {
        try? fileManager.removeItem(at: rootDirectory)
        try? fileManager.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        trimState.withLock {
            $0.writesSinceTrim = 0
            $0.lastTrimDate = Date()
            $0.isTrimming = false
        }
        Logger.cache.info("Disk thumbnail cache cleared")
    }

    /// Cumulative disk-cache activity. This intentionally excludes per-file
    /// timing so callers can sample it without adding work to scroll paths.
    var metrics: Metrics {
        let snapshot = stats.withLock { $0 }
        return Metrics(
            hits: snapshot.hits,
            misses: snapshot.misses,
            writes: snapshot.writes,
            trimmedBytes: snapshot.trimmedBytes
        )
    }

    /// Explicit maintenance hook for diagnostics and future settings UI.
    /// Normal writes still use the throttled path below.
    func trimNow() {
        trimIfNeeded()
    }

    /// Explicit (and intentionally non-hot-path) capacity sample for a
    /// diagnostics screen or a performance run.
    func storageStatus() -> StorageStatus {
        StorageStatus(usedBytes: currentUsageBytes(), limitBytes: byteLimit)
    }

    private func cacheURL(for sourceURL: URL, maxPixelSize: CGFloat) -> URL {
        let bucket = ThumbnailPixelTiers.bucket(for: maxPixelSize)
        return
            rootDirectory
            .appendingPathComponent("\(bucket)", isDirectory: true)
            .appendingPathComponent("\(sourceKey(sourceURL))-\(bucket).png")
    }

    private func sourceKey(_ url: URL) -> String {
        let attributes = try? fileManager.attributesOfItem(atPath: url.path)
        let modified = (attributes?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let size = attributes?[.size] as? NSNumber
        // Same-size atomic replacements can preserve the modification date.
        let fileNumber = (attributes?[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
        let variant =
            switch url.pathExtension.lowercased() {
            case "mp4", "mov", "m4v": "|video-cover-1|\(fileNumber)"
            case "pdf": "|pdf-media-1|\(fileNumber)"
            case "md", "markdown": "|markdown-paper-8|\(fileNumber)"
            default: ""
            }
        let input = "\(url.standardizedFileURL.path)|\(modified)|\(size?.int64Value ?? 0)\(variant)"
        return SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func trimIfNeededThrottled() {
        let shouldTrim = trimState.withLock { state in
            state.writesSinceTrim += 1
            guard !state.isTrimming else { return false }
            let now = Date()
            guard
                state.writesSinceTrim >= trimWriteInterval
                    || now.timeIntervalSince(state.lastTrimDate) >= trimTimeInterval
            else { return false }
            state.writesSinceTrim = 0
            state.lastTrimDate = now
            state.isTrimming = true
            return true
        }
        guard shouldTrim else { return }
        trimIfNeeded()
        trimState.withLock {
            $0.isTrimming = false
        }
    }

    private func trimIfNeeded() {
        let signpost = PerformanceSignposts.beginDiskThumbnailTrim()
        defer { PerformanceSignposts.endDiskThumbnailTrim(signpost) }
        guard
            let enumerator = fileManager.enumerator(
                at: rootDirectory,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
            )
        else { return }
        var entries: [(URL, Int, Date)] = []
        var total = 0
        for case let url as URL in enumerator {
            guard
                let values = try? url.resourceValues(
                    forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
                ), values.isRegularFile == true
            else { continue }
            let size = values.fileSize ?? 0
            total += size
            entries.append((url, size, values.contentModificationDate ?? .distantPast))
        }
        guard total > byteLimit else { return }
        let originalTotal = total
        for entry in entries.sorted(by: { $0.2 < $1.2 }) {
            try? fileManager.removeItem(at: entry.0)
            total -= entry.1
            if total <= byteLimit * 9 / 10 { break }
        }
        Logger.cache.info(
            "Disk thumbnail cache trimmed from \(originalTotal, privacy: .public) to \(total, privacy: .public) bytes"
        )
        let removedBytes = originalTotal - total
        stats.withLock { $0.trimmedBytes += removedBytes }
    }

    private func currentUsageBytes() -> Int {
        guard
            let enumerator = fileManager.enumerator(
                at: rootDirectory,
                includingPropertiesForKeys: [.fileSizeKey]
            )
        else { return 0 }
        return enumerator.reduce(into: 0) { total, item in
            guard let url = item as? URL,
                let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                values.isRegularFile == true
            else { return }
            total += values.fileSize ?? 0
        }
    }
}
