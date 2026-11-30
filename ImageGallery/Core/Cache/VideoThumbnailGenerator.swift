import AVFoundation
import AppKit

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
    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0, LibraryMediaKind.candidate(for: url) == .video else { return nil }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) { return cached }
        await VideoThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else { await VideoThumbnailLimiter.shared.release(); return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        let frame = try? await generator.image(at: .zero).image
        await VideoThumbnailLimiter.shared.release()
        guard !Task.isCancelled, let frame else { return nil }
        let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize, cost: frame.bytesPerRow * frame.height)
        return image
    }
}
