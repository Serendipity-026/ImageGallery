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

extension NativePhotoCollectionItem {
    func mediaDuration(of cover: NSImage) -> Double? {
        AudioThumbnailGenerator.details(of: cover)?.duration ?? VideoThumbnailGenerator.duration(of: cover)
    }

    func trackMedia(at point: NSPoint) {
        guard isHovered, !isShowingPlaceholder, configuration?.isUnavailable == false,
              isPlayableCell, let url = photo?.fileURL,
              let cover = videoPreview?.cover ?? thumbnailView.image,
              let duration = mediaDuration(of: cover),
              thumbnailView.visibleRect.contains(point), thumbnailView.bounds.width > 0,
              view.window?.isKeyWindow == true, NSEvent.pressedMouseButtons == 0 else {
            stopMediaPreview()
            return
        }
        if AudioThumbnailGenerator.details(of: cover) != nil {
            let seconds = VideoGridPreview.position(fraction: point.x / thumbnailView.bounds.width, duration: duration)
            showMediaTime(seconds, duration: duration)
            return
        }
        let preview = videoPreview ?? VideoGridPreview(url: url, cover: cover, duration: duration)
        videoPreview = preview
        preview.move(to: point.x / thumbnailView.bounds.width) { [weak self, weak preview] frame, seconds in
            guard let self, let preview, videoPreview === preview, isHovered,
                  let window = view.window, window.isKeyWindow,
                  thumbnailView.visibleRect.contains(thumbnailView.convert(window.mouseLocationOutsideOfEventStream, from: nil))
            else { return }
            thumbnailView.image = frame
            showMediaTime(seconds, duration: duration)
        }
    }

    private func showMediaTime(_ seconds: Double, duration: Double) {
        let firstFrame = mediaPreviewTime == nil
        mediaPreviewTime = seconds
        if firstFrame { updateHoverPresentation(animated: false) }
        updateBadge()
        let line = mediaProgress ?? CALayer()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if mediaProgress == nil {
            line.backgroundColor = NSColor.white.withAlphaComponent(0.9).cgColor
            thumbnailView.layer?.addSublayer(line)
            mediaProgress = line
        }
        let bounds = thumbnailView.bounds
        line.frame = CGRect(x: 0, y: thumbnailView.isFlipped ? bounds.height - 3 : 0,
                            width: bounds.width * min(1, max(0, seconds / duration)), height: 3)
        CATransaction.commit()
    }

    func stopMediaPreview() {
        guard videoPreview != nil || mediaPreviewTime != nil else { return }
        let preview = videoPreview
        preview?.cancel()
        videoPreview = nil
        mediaPreviewTime = nil
        mediaProgress?.removeFromSuperlayer()
        mediaProgress = nil
        updateHoverPresentation(animated: false)
        if let preview { thumbnailView.image = preview.cover }
        updateBadge()
    }
}
