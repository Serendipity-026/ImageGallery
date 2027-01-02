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
    private static let failures = ThumbnailFailureCache()

    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0, LibraryMediaKind.candidate(for: url) == .video else { return nil }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) { return cached }
        guard let attempt = await failures.begin(url, pixelSize: Int(maxPixelSize)),
              !Task.isCancelled else { return nil }
        // A small hover frame must never populate a larger disk bucket.
        let persist = CGFloat(ThumbnailPixelTiers.bucket(for: maxPixelSize)) == maxPixelSize
            && ThumbnailPixelTiers.isDiskCacheable(maxPixelSize)
        if persist, let cached = await loadDiskCover(url: url, maxPixelSize: maxPixelSize) {
            ThumbnailCache.shared.set(cached, url: url, maxPixelSize: maxPixelSize)
            return cached
        }
        guard !Task.isCancelled else { return nil }
        return await decodeCover(url: url, maxPixelSize: maxPixelSize, persist: persist, attempt: attempt)
    }

    /// Loads a persisted cover and reattaches its duration metadata.
    private static func loadDiskCover(url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard let cached = await DiskThumbnailCache.shared.loadCover(for: url, tier: maxPixelSize),
              !Task.isCancelled else { return nil }
        let duration = (try? await AVURLAsset(url: url).load(.duration))?.seconds
        guard !Task.isCancelled else { return nil }
        if let duration, duration.isFinite, duration > 0 {
            durations.setObject(NSNumber(value: duration), forKey: cached)
        }
        return cached
    }

    /// Decodes a fresh cover under the decode limiter and persists it.
    private static func decodeCover(
        url: URL,
        maxPixelSize: CGFloat,
        persist: Bool,
        attempt: ThumbnailFailureCache.Attempt
    ) async -> NSImage? {
        await VideoThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else {
            await VideoThumbnailLimiter.shared.release()
            return nil
        }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            await VideoThumbnailLimiter.shared.release()
            return cached
        }
        let firstDecode = PerformanceMetricsRecorder.shared.startupMilestone("FirstVideoDecodeStart")
        defer {
            if firstDecode { PerformanceMetricsRecorder.shared.startupMilestone("FirstVideoDecodeEnd") }
        }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        let duration = (try? await generator.asset.load(.duration))?.seconds
        let seconds = duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let tolerance = CMTime(seconds: min(0.25, (seconds ?? 1) * 0.04), preferredTimescale: 600)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        let frame = await bestFrame(generator: generator, seconds: seconds)
        await VideoThumbnailLimiter.shared.release()
        guard !Task.isCancelled else { return nil }
        guard let frame else {
            await failures.record(attempt)
            Logger.cache.debug(
                "Video thumbnail unavailable: \(url.lastPathComponent, privacy: .private)"
            )
            return nil
        }
        let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
        if let seconds { durations.setObject(NSNumber(value: seconds), forKey: image) }
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize, cost: frame.bytesPerRow * frame.height)
        if persist {
            DiskThumbnailCache.shared.storeCover(frame, for: url, tier: maxPixelSize, revision: attempt.revision)
        }
        return image
    }

    /// Picks the highest-scoring sample, stopping once a clearly detailed
    /// frame is found. Most videos need only one decode.
    private static func bestFrame(generator: AVAssetImageGenerator, seconds: Double?) async -> CGImage? {
        var frame: CGImage?
        var bestScore = -1
        for position in coverPositions(duration: seconds) {
            guard !Task.isCancelled else { break }
            let time = CMTime(seconds: position, preferredTimescale: 600)
            guard let candidate = await frameImage(generator, at: time)?.image else { continue }
            let score = await coverScore(candidate)
            if score > bestScore { bestScore = score; frame = candidate }
            // Keep the best fallback even for intentionally uniform or
            // low-key footage.
            if score >= 32 { break }
        }
        return frame
    }

    // Duration belongs to the exact cached frame, including its invalidation.
    private static let durations = NSMapTable<NSImage, NSNumber>.weakToStrongObjects()

    static func duration(of image: NSImage) -> Double? {
        durations.object(forKey: image)?.doubleValue
    }

    static func frameImage(_ generator: AVAssetImageGenerator, at time: CMTime) async -> (image: CGImage, actualTime: CMTime)? {
        await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { image, actualTime, _ in
                continuation.resume(returning: image.map { ($0, actualTime) })
            }
        }
    }

    static func coverPositions(duration: Double?) -> [Double] {
        guard let duration, duration.isFinite, duration > 0 else { return [0, 0.1] }
        return [duration * 0.12, duration * 0.46, duration * 0.76, 0]
    }

    nonisolated static func coverScore(_ frame: CGImage) async -> Int {
        // A tiny luminance histogram rejects black leaders and blank frames
        // without reading the full bitmap on the main thread.
        var pixels = [UInt8](repeating: 0, count: 256)
        return pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: 16, height: 16,
                                          bitsPerComponent: 8, bytesPerRow: 16,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return 32 }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: 16, height: 16))
            let values = buffer.sorted()
            let spread = Int(values[242]) - Int(values[13])
            let midtone = min(Int(values[128]), 255 - Int(values[128]))
            return spread + min(24, midtone / 2)
        }
    }
}
