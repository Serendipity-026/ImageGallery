import AVFoundation
import AppKit
import os

/// Bounds simultaneous video decodes while collection cells are rapidly reused.
private actor VideoThumbnailLimiter {
    static let shared = VideoThumbnailLimiter()
    private var running = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        if running < 2 { running += 1; return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty { running -= 1 }
        else { waiters.removeFirst().resume() }
    }
}

@MainActor
enum VideoThumbnailGenerator {
    private struct FailureKey: Hashable {
        let path: String
        let pixelSize: Int
    }

    /// A corrupt file or one whose first frame is not decodable would otherwise
    /// be re-decoded on every cell reuse. Failures are remembered briefly so a
    /// replaced file is picked up again without scrolling being endless retries.
    private static var failures: [FailureKey: Date] = [:]
    private static let failureTTL: TimeInterval = 600

    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0, LibraryMediaKind.candidate(for: url) == .video else { return nil }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) { return cached }
        let key = FailureKey(path: url.standardizedFileURL.path, pixelSize: Int(maxPixelSize))
        if let failedAt = failures[key], Date.now.timeIntervalSince(failedAt) < failureTTL { return nil }
        await VideoThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else { await VideoThumbnailLimiter.shared.release(); return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        var frame: CGImage?
        do {
            frame = try await generator.image(at: .zero).image
        } catch {
            // Some containers only expose decodable frames after the very
            // start; one fallback attempt is cheaper than a permanent failure.
            frame = nil
        }
        if frame == nil, !Task.isCancelled {
            frame = try? await generator.image(
                at: CMTime(seconds: 0.1, preferredTimescale: 600)
            ).image
        }
        await VideoThumbnailLimiter.shared.release()
        guard !Task.isCancelled else { return nil }
        guard let frame else {
            failures[key] = .now
            Logger.cache.debug(
                "Video thumbnail unavailable: \(url.lastPathComponent, privacy: .private)"
            )
            return nil
        }
        failures[key] = nil
        let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize, cost: frame.bytesPerRow * frame.height)
        return image
    }
}
