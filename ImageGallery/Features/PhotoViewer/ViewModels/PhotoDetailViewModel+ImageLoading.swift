//
//  PhotoDetailViewModel+ImageLoading.swift
//  ImageGallery
//
//  Primary image loading, cached-preview installation, and neighbor prefetch.
//


import AppKit
import CoreGraphics
import Foundation

// MARK: - Image loading
extension PhotoDetailViewModel {
    func retryImageLoad() {
        guard loadFailed else { return }
        loadFailed = false
        hasFinalPreview = false
        retryNonce &+= 1
    }

    /// Starts loading a replacement preview for a new selection.
    ///
    /// The Viewer title, inspector and toolbar move to the selected photo in
    /// the same update. Do not leave the previous bitmap on screen while that
    /// happens: a slow decode must show a neutral loading state rather than
    /// make it appear that actions for the new photo still affect the old one.
    /// Cached previews are installed immediately by the loader below.
    func prepareImageLoad(for photoID: UUID, sourceURL: URL) {
        guard loadedImagePhotoID != photoID || loadedImageSourceURL != sourceURL else { return }
        loadedImage = nil
        loadedImagePhotoID = nil
        loadedImageSourceURL = nil
        loadFailed = false
        hasFinalPreview = false
    }

    /// Uses an already-decoded grid or list rendition as the first frame
    /// for a newly selected photo. The full viewer rendition later replaces
    /// these pixels under the same photo identity, so zoom state and the
    /// navigation transition remain stable.
    func installCachedPreview(_ image: NSImage, for photoID: UUID, sourceURL: URL) {
        guard currentPhotoID == photoID,
              currentPhoto?.fileURL == sourceURL,
              loadedImagePhotoID != photoID || loadedImageSourceURL != sourceURL else { return }
        handlePhotoChanged()
        loadedImage = image
        loadedImagePhotoID = photoID
        loadedImageSourceURL = sourceURL
        loadFailed = false
        hasFinalPreview = false
    }

    /// Registers the exact viewer preview request so a rapid selection change
    /// can release it before the detached ImageIO work begins.
    func registerVisibleImageRequest(
        at url: URL,
        maxPixelSize: CGFloat = PhotoViewerImageRequest.maxPixelSize
    ) {
        visibleImageRequestURL = url
        visibleImageRequestPixelSize = maxPixelSize
    }

    /// Starts a new viewer selection without allowing previews from the prior
    /// selection to keep competing for decode capacity while the replacement
    /// image is loading. Clear stale pixels synchronously as well: SwiftUI
    /// schedules the replacement `.task` after state propagation, so waiting
    /// for that task leaves one render pass where the title has advanced but
    /// the previous photograph can still be visible.
    func beginPhotoChange() {
        cancelZoomFeedbackTask()
        cancelVisibleImageRequest()
        cancelPrefetch()

        guard let currentPhotoID else {
            loadedImage = nil
            loadedImagePhotoID = nil
            loadedImageSourceURL = nil
            loadFailed = false
            hasFinalPreview = false
            return
        }
        guard let sourceURL = currentPhoto?.fileURL else { return }
        prepareImageLoad(for: currentPhotoID, sourceURL: sourceURL)
    }

    /// Refreshes the caller's photo snapshot without disturbing the current
    /// frame when it still represents the same photo. Metadata changes such
    /// as a tag update should not reset a user's zoomed position.
    func updatePhotosSnapshot(_ newPhotos: [Photo]) {
        let previousPhotoID = currentPhotoID
        let previousSourceURL = currentPhoto?.fileURL
        photos = newPhotos
        let didRelinkCurrentPhoto = currentPhotoID == previousPhotoID
            && currentPhoto?.fileURL != previousSourceURL
        if didRelinkCurrentPhoto {
            prepareSourceRefreshTransition()
        }
        if currentPhotoID != previousPhotoID || didRelinkCurrentPhoto {
            beginPhotoChange()
        }
    }

    func cancelViewerImageRequests() {
        previewResizeTask?.cancel()
        previewResizeTask = nil
        cancelVisibleImageRequest()
        cancelPrefetch()
    }
}

// MARK: - Loading + Prefetch
extension PhotoDetailViewModel {
    /// 加载大图。
    func loadPreview(
        at url: URL,
        maxPixelSize: CGFloat,
        priority: ThumbnailRequestPriority = .visible
    ) async -> NSImage? {
        let image = await ImageLoader.loadImageAsync(
            at: url,
            maxPixelSize: maxPixelSize,
            priority: priority,
            usesDiskCache: maxPixelSize <= PhotoViewerImageRequest.maxPixelSize
        )
        return Task.isCancelled ? nil : image
    }

    /// 后台预加载相邻大图进 ThumbnailCache。只保留一个可取消任务，避免快速切图时堆积解码。
    func prefetchNeighborImages() {
        cancelPrefetch()
        // Neighbours of a document are decoded by Quick Look, not by the image
        // loader, and the document itself has no photo rendition to prefetch.
        guard let current = currentPhoto,
              (LibraryMediaKind.candidate(for: current.fileURL) ?? .image) == .image
        else { return }
        let offsets = neighborPrefetchDirection < 0
            ? [-1, -2, 1, 2]
            : [1, 2, -1, -2]
        let candidates = offsets
            .map { currentIndex + $0 }
            .filter { photos.indices.contains($0) }
            .filter { (LibraryMediaKind.candidate(for: photos[$0].fileURL) ?? .image) == .image }
            .map { photos[$0].fileURL }
        guard !candidates.isEmpty else {
            return
        }
        prefetchedNeighborURLs = candidates
        // Keep the immediately likely path crisp, without decoding four 4K
        // previews at once when a user is rapidly browsing a large library.
        let pixelSize = viewerPreviewPixelSize
        prefetchedNeighborRequests = candidates.enumerated().map { index, url in
            (url: url, pixelSize: index < 2 ? pixelSize : PhotoViewerImageRequest.maxPixelSize)
        }
        let requests = prefetchedNeighborRequests
        prefetchTask = Task { @MainActor [weak self, requests] in
            guard let self else { return }
            for request in requests {
                guard !Task.isCancelled else { return }
                if ThumbnailCache.shared.get(url: request.url, maxPixelSize: request.pixelSize) != nil { continue }
                _ = await self.loadPreview(
                    at: request.url,
                    maxPixelSize: request.pixelSize,
                    priority: .prefetch
                )
            }
        }
    }

    func cancelPrefetch() {
        prefetchTask?.cancel()
        prefetchTask = nil
        let requests = prefetchedNeighborRequests
        prefetchedNeighborURLs = []
        prefetchedNeighborRequests = []
        for request in requests {
            // Viewer previews deliberately bypass the persistent thumbnail
            // cache, so their request key differs from grid prefetches.
            ImageLoader.cancelThumbnailPrefetch(
                at: request.url,
                maxPixelSize: request.pixelSize,
                usesDiskCache: request.pixelSize <= PhotoViewerImageRequest.maxPixelSize
            )
        }
    }

    private func cancelVisibleImageRequest() {
        guard let url = visibleImageRequestURL else { return }
        visibleImageRequestURL = nil
        let pixelSize = visibleImageRequestPixelSize ?? PhotoViewerImageRequest.maxPixelSize
        visibleImageRequestPixelSize = nil
        ImageLoader.cancelVisibleThumbnailRequest(
            at: url,
            maxPixelSize: pixelSize,
            usesDiskCache: pixelSize <= PhotoViewerImageRequest.maxPixelSize
        )
    }
}
