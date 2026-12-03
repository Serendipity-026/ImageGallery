import AppKit

/// Thumbnail decoding and hover warmup for the AppKit grid cell.
extension NativePhotoCollectionItem {

    func loadThumbnail(photo: Photo, configuration: Configuration) {
        imageTask?.cancel()
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)

        if let kind = LibraryMediaKind.candidate(for: url), kind != .image {
            if kind == .webLink,
               let cover = MediaFileValidator.webLinkCoverData(at: url),
               let image = NSImage(data: cover) {
                thumbnailView.image = image
                isShowingPlaceholder = false
                layoutPhotoContent()
                imageTask = nil
                return
            }
            // Reused cells restore an already-rendered video or document
            // thumbnail synchronously, exactly like photographs, so scrolling
            // a mixed library does not flash the generic symbol.
            if let cachedImage = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
                thumbnailView.image = cachedImage
                isShowingPlaceholder = false
                layoutPhotoContent()
                imageTask = nil
                return
            }
            let symbol = kind == .video ? "film" : (kind == .audio ? "waveform" : (kind == .webLink ? "globe" : "doc.text"))
            thumbnailView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            isShowingPlaceholder = true
            layoutPhotoContent()
            switch kind {
            case .video:
                imageTask = Task { [weak self] in
                    let image = await VideoThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    guard !Task.isCancelled, self?.photo?.id == photoID, let image else { return }
                    self?.thumbnailView.image = image
                    self?.isShowingPlaceholder = false
                    self?.layoutPhotoContent()
                }
            case .document:
                imageTask = Task { [weak self] in
                    let image = await DocumentThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    guard !Task.isCancelled, self?.photo?.id == photoID, let image else { return }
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
            layoutPhotoContent()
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
        layoutPhotoContent()
        imageTask = Task { [weak self] in
            let image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled,
                  self?.photo?.id == photoID else { return }
            self?.thumbnailView.image = image
            self?.isShowingPlaceholder = image == nil
            self?.layoutPhotoContent()
        }
    }

    func setHovered(_ hovered: Bool) {
        guard isHovered != hovered else { return }
        isHovered = hovered
        updateSelectionAppearance()
        layoutPhotoContent()
        updateHoverPresentation(animated: true)
        hoverWarmupTask?.cancel()
        guard hovered, let url = photo?.fileURL,
              LibraryMediaKind.candidate(for: url) == .image else { return }
        hoverWarmupTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
    }
}
