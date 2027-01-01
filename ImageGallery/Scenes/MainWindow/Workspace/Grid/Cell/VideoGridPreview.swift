import AppKit
import AVFoundation

/// One silent, bounded decoder for the hovered item. Pointer events replace
/// the pending position instead of creating a queue of work while scrubbing.
@MainActor
final class VideoGridPreview {
    let cover: NSImage
    private let generator: AVAssetImageGenerator
    private let duration: Double
    private var target: Double = 0
    private var task: Task<Void, Never>?
    private var started = false

    init(url: URL, cover: NSImage, duration: Double) {
        self.cover = cover
        self.duration = duration
        generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 512, height: 512)
        let tolerance = CMTime(seconds: min(0.12, duration / 50), preferredTimescale: 600)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
    }

    static func position(fraction: CGFloat, duration: Double) -> Double {
        let clamped = min(max(fraction, 0), 1)
        return min(Double(clamped) * duration, max(0, duration - min(0.05, duration / 10)))
    }

    func move(to fraction: CGFloat, display: @escaping (NSImage, Double) -> Void) {
        target = Self.position(fraction: fraction, duration: duration)
        guard task == nil else { return }
        task = Task { [weak self] in
            guard let self else { return }
            defer { task = nil }
            if !started { try? await Task.sleep(for: .milliseconds(260)) }
            while !Task.isCancelled {
                started = true
                let requested = target
                let time = CMTime(seconds: requested, preferredTimescale: 600)
                if let result = await VideoThumbnailGenerator.frameImage(generator, at: time), !Task.isCancelled {
                    let frame = NSImage(cgImage: result.image, size: cover.size)
                    display(frame, result.actualTime.seconds)
                }
                try? await Task.sleep(for: .milliseconds(75))
                if requested == target { break }
            }
        }
    }

    func cancel() {
        task?.cancel()
        generator.cancelAllCGImageGeneration()
    }
}
