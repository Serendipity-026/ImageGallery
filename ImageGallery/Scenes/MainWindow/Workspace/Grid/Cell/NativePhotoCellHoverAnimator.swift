//
//  NativePhotoCellHoverAnimator.swift
//  ImageGallery
//
//  Hover lift, caption fade, and hover warmup for one AppKit grid cell.
//  Reach it through `item.hoverAnimator`.
//

import AppKit
import QuartzCore

@MainActor
struct NativePhotoCellHoverAnimator {
    let item: NativePhotoCollectionItem

    func setHovered(_ hovered: Bool) {
        guard item.isHovered != hovered else { return }
        if !hovered { item.mediaPreview.stopMediaPreview() }
        item.isHovered = hovered
        item.updateSelectionAppearance()
        updatePresentation(animated: true)
        item.hoverWarmupTask?.cancel()
        guard hovered, let url = item.photo?.fileURL,
              LibraryMediaKind.candidate(for: url) == .image else { return }
        let scroll = item.view.enclosingScrollView as? NativePhotoGridScrollView
        let entered = ContinuousClock.now
        item.hoverWarmupTask = Task { [weak scroll] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            // A stationary pointer can enter many cells as the document moves.
            // Keep hover styling, but leave viewer-sized decoding for a deliberate pause.
            if let wheel = scroll?.lastWheelTime, wheel >= entered - .milliseconds(200) { return }
            PerformanceMetricsRecorder.shared.recordEvent("GridHoverWarmup")
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
    }

    /// Hover is a light "pick the photo up" affordance: the whole thumbnail
    /// canvas moves 2pt, and a filename caption fades up from its bottom edge
    /// only when the permanent filename is off. Selection suppresses the lift
    /// so the selected cell never shifts under the pointer.
    func updatePresentation(animated: Bool) {
        updateLift(animated: animated)
        updateCaption(animated: animated)
    }

    func updateLift(animated: Bool) {
        guard let layer = item.thumbnailCanvasView.layer else { return }
        let shouldLift = item.isHovered && !item.isSelected && !reduceMotionOverride
        let target = shouldLift
            ? CATransform3DMakeTranslation(0, -2, 0)
            : CATransform3DIdentity

        let duration: TimeInterval = animated ? Animations.hoverFeedbackDuration : 0
        guard duration > 0 else {
            layer.removeAnimation(forKey: "hoverLift")
            layer.transform = target
            return
        }
        guard !CATransform3DEqualToTransform(layer.transform, target) else { return }
        let animation = CABasicAnimation(keyPath: "transform")
        animation.fromValue = NSValue(caTransform3D: layer.presentation()?.transform ?? layer.transform)
        animation.toValue = NSValue(caTransform3D: target)
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.transform = target
        layer.add(animation, forKey: "hoverLift")
    }

    private func updateCaption(animated: Bool) {
        guard let configuration = item.configuration, item.photo != nil,
              let layer = item.hoverCaptionContainer.layer else { return }
        let shouldShow = item.isHovered
            && !configuration.showFilename
            && item.mediaPreviewTime == nil
            && !item.hoverCaptionLabel.isHidden
        if shouldShow { item.hoverCaptionContainer.isHidden = false }

        let targetAlpha: CGFloat = shouldShow ? 1 : 0
        let targetTransform = shouldShow
            ? CATransform3DIdentity
            : CATransform3DMakeTranslation(0, -6, 0)
        let duration: TimeInterval = animated ? Animations.hoverFeedbackDuration : 0

        guard duration > 0 else {
            layer.removeAnimation(forKey: "hoverCaptionOpacity")
            layer.removeAnimation(forKey: "hoverCaptionTransform")
            item.hoverCaptionContainer.alphaValue = targetAlpha
            layer.transform = targetTransform
            if !shouldShow { item.hoverCaptionContainer.isHidden = true }
            return
        }

        // Repeated tracking updates must not restart an in-flight fade.
        guard item.hoverCaptionContainer.alphaValue != targetAlpha ||
              !CATransform3DEqualToTransform(layer.transform, targetTransform) else { return }
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = layer.presentation()?.opacity ?? layer.opacity
        opacity.toValue = Float(targetAlpha)
        opacity.duration = duration
        opacity.timingFunction = CAMediaTimingFunction(name: .easeOut)
        item.hoverCaptionContainer.alphaValue = targetAlpha
        layer.add(opacity, forKey: "hoverCaptionOpacity")

        let transform = CABasicAnimation(keyPath: "transform")
        transform.fromValue = NSValue(caTransform3D: layer.presentation()?.transform ?? layer.transform)
        transform.toValue = NSValue(caTransform3D: targetTransform)
        transform.duration = duration
        transform.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.transform = targetTransform
        layer.add(transform, forKey: "hoverCaptionTransform")
    }
}

extension NativePhotoCollectionItem {
    /// Hover lift, caption fade, and warmup bound to this cell.
    var hoverAnimator: NativePhotoCellHoverAnimator { NativePhotoCellHoverAnimator(item: self) }
}
