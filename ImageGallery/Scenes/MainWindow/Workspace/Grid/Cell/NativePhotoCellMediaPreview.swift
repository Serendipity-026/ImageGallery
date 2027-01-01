//
//  NativePhotoCellMediaPreview.swift
//  ImageGallery
//
//  Scrub preview and duration readout for video/audio cells in the grid.
//  Reach it through `item.mediaPreview`.
//

import AppKit
import QuartzCore

@MainActor
struct NativePhotoCellMediaPreview {
    let item: NativePhotoCollectionItem

    func mediaDuration(of cover: NSImage) -> Double? {
        AudioThumbnailGenerator.details(of: cover)?.duration ?? VideoThumbnailGenerator.duration(of: cover)
    }

    func trackMedia(at point: NSPoint) {
        guard item.isHovered, !item.isShowingPlaceholder, item.configuration?.isUnavailable == false,
              item.isPlayableCell, let url = item.photo?.fileURL,
              let cover = item.videoPreview?.cover ?? item.thumbnailView.image,
              let duration = mediaDuration(of: cover),
              item.thumbnailView.visibleRect.contains(point), item.thumbnailView.bounds.width > 0,
              item.view.window?.isKeyWindow == true, NSEvent.pressedMouseButtons == 0 else {
            stopMediaPreview()
            return
        }
        if AudioThumbnailGenerator.details(of: cover) != nil {
            let seconds = VideoGridPreview.position(fraction: point.x / item.thumbnailView.bounds.width, duration: duration)
            showMediaTime(seconds, duration: duration)
            return
        }
        let preview = item.videoPreview ?? VideoGridPreview(url: url, cover: cover, duration: duration)
        item.videoPreview = preview
        preview.move(to: point.x / item.thumbnailView.bounds.width) { [weak item, weak preview] frame, seconds in
            guard let item, let preview, item.videoPreview === preview, item.isHovered,
                  let window = item.view.window, window.isKeyWindow,
                  item.thumbnailView.visibleRect.contains(item.thumbnailView.convert(window.mouseLocationOutsideOfEventStream, from: nil))
            else { return }
            item.thumbnailView.image = frame
            item.mediaPreview.showMediaTime(seconds, duration: duration)
        }
    }

    func showMediaTime(_ seconds: Double, duration: Double) {
        let firstFrame = item.mediaPreviewTime == nil
        item.mediaPreviewTime = seconds
        if firstFrame { item.hoverAnimator.updatePresentation(animated: false) }
        item.metadataPresenter.updateBadge()
        let line = item.mediaProgress ?? CALayer()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if item.mediaProgress == nil {
            line.backgroundColor = NSColor.white.withAlphaComponent(0.9).cgColor
            item.thumbnailView.layer?.addSublayer(line)
            item.mediaProgress = line
        }
        let bounds = item.thumbnailView.bounds
        line.frame = CGRect(x: 0, y: item.thumbnailView.isFlipped ? bounds.height - 3 : 0,
                            width: bounds.width * min(1, max(0, seconds / duration)), height: 3)
        CATransaction.commit()
    }

    func stopMediaPreview() {
        guard item.videoPreview != nil || item.mediaPreviewTime != nil else { return }
        let preview = item.videoPreview
        preview?.cancel()
        item.videoPreview = nil
        item.mediaPreviewTime = nil
        item.mediaProgress?.removeFromSuperlayer()
        item.mediaProgress = nil
        item.hoverAnimator.updatePresentation(animated: false)
        if let preview { item.thumbnailView.image = preview.cover }
        item.metadataPresenter.updateBadge()
    }
}

extension NativePhotoCollectionItem {
    /// Video/audio scrub preview bound to this cell.
    var mediaPreview: NativePhotoCellMediaPreview { NativePhotoCellMediaPreview(item: self) }
}
