import AppKit

/// Thumbnail decoding and hover warmup for the AppKit grid cell.
extension NativePhotoCollectionItem {

    func loadThumbnail(photo: Photo, configuration: Configuration) {
        imageTask?.cancel()
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)

        defer {
            PerformanceMetricsRecorder.shared.recordGridThumbnailRequest(id: photoID, placeholder: isShowingPlaceholder)
        }

        if let kind = mediaKind, kind != .image {
            if kind == .webLink,
               let cover = MediaFileValidator.webLinkCoverData(at: url),
               let image = NSImage(data: cover) {
                thumbnailView.image = image
                isShowingPlaceholder = false
                imageTask = nil
                return
            }
            // Reused cells restore an already-rendered video or document
            // thumbnail synchronously, exactly like photographs, so scrolling
            // a mixed library does not flash the generic symbol.
            if let cachedImage = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
                thumbnailView.image = cachedImage
                isShowingPlaceholder = false
                imageTask = nil
                return
            }
            let symbol = kind == .video ? "film" : (kind == .audio ? "waveform" : (kind == .webLink ? "globe" : "doc.text"))
            thumbnailView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            isShowingPlaceholder = true
            switch kind {
            case .video, .audio:
                let start = PerformanceMetricsRecorder.shared.beginThumbnail(url)
                imageTask = Task { [weak self] in
                    let image: NSImage?
                    if kind == .audio {
                        image = await AudioThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    } else {
                        image = await VideoThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    }
                    guard !Task.isCancelled, self?.photo?.id == photoID, let image else {
                        PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: false)
                        return
                    }
                    PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: true)
                    self?.thumbnailView.image = image
                    self?.isShowingPlaceholder = false
                    self?.updateBadge()
                    if let self, isHovered, let window = view.window {
                        trackMedia(at: thumbnailView.convert(window.mouseLocationOutsideOfEventStream, from: nil))
                    }
                }
            case .document:
                let start = PerformanceMetricsRecorder.shared.beginThumbnail(url)
                imageTask = Task { [weak self] in
                    let image = await DocumentThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    guard !Task.isCancelled, self?.photo?.id == photoID, let image else {
                        PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: false)
                        return
                    }
                    PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: true)
                    self?.thumbnailView.image = image
                    self?.isShowingPlaceholder = false
                    self?.layoutPhotoContent()
                }
            default:
                imageTask = nil
            }
            return
        }

        // A split-view transition can make AppKit recycle otherwise unchanged
        // visible items while their frames are being recomputed. Restore an
        // already-decoded thumbnail synchronously so the cell never renders a
        // placeholder frame between reuse and the async task's next turn.
        if let cachedImage = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            thumbnailView.image = cachedImage
            isShowingPlaceholder = false
            imageTask = nil
            return
        }

        // A lower-resolution cache entry is still the same photograph. Show
        // it while the exact rendition is promoted rather than flashing the
        // generic image icon between page switches or cache-size changes.
        if let preview = ThumbnailCache.shared.bestAvailablePreview(
            url: url,
            targetPixelSize: maxPixelSize
        ) {
            thumbnailView.image = preview
            isShowingPlaceholder = false
        } else {
            isShowingPlaceholder = true
            thumbnailView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        }
        let start = PerformanceMetricsRecorder.shared.beginThumbnail(url)
        imageTask = Task { [weak self] in
            let image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
            // Never replace an already usable preview with nil on decode failure.
            guard !Task.isCancelled, self?.photo?.id == photoID, let image else {
                PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: false)
                return
            }
            PerformanceMetricsRecorder.shared.finishThumbnail(start, assigned: true)
            self?.thumbnailView.image = image
            self?.isShowingPlaceholder = false
            self?.layoutPhotoContent()
        }
    }

    func setHovered(_ hovered: Bool) {
        guard isHovered != hovered else { return }
        if !hovered { stopMediaPreview() }
        isHovered = hovered
        updateSelectionAppearance()
        updateHoverPresentation(animated: true)
        hoverWarmupTask?.cancel()
        guard hovered, let url = photo?.fileURL,
              LibraryMediaKind.candidate(for: url) == .image else { return }
        let scroll = view.enclosingScrollView as? NativePhotoGridScrollView
        let entered = ContinuousClock.now
        hoverWarmupTask = Task { [weak scroll] in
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
}
