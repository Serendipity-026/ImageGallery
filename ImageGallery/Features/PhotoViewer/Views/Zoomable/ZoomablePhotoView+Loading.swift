import AppKit
import SwiftUI

extension ZoomablePhotoView {
    // MARK: - Load Current Image

    /// 加载当前 photo。
    func loadCurrentImage() async {
        guard let photo = viewModel.currentPhoto else {
            await MainActor.run {
                viewModel.loadedImage = nil
                viewModel.loadedImagePhotoID = nil
                viewModel.loadedImageSourceURL = nil
                viewModel.loadFailed = false
                viewModel.loadProgress = 0
            }
            return
        }

        let url = photo.fileURL
        let isRefiningCurrentPhoto = viewModel.loadedImagePhotoID == photo.id
            && viewModel.loadedImageSourceURL == url
        await MainActor.run {
            viewModel.prepareImageLoad(for: photo.id, sourceURL: url)
        }

        let previewPixelSize = viewModel.viewerPreviewPixelSize
        // A grid, list, or filmstrip rendition is still a meaningful
        // first frame. Promote it immediately when available, then refine it
        // in place with the viewer-sized decode. This replaces the generic
        // loading canvas with the right photograph without making a cached
        // low-resolution preview look like a second navigation event.
        let cachedPreview = ThumbnailCache.shared.bestAvailablePreview(
            url: url,
            targetPixelSize: previewPixelSize
        )
        let installedCachedPreview = !isRefiningCurrentPhoto && cachedPreview != nil
        if let cachedPreview {
            await MainActor.run {
                guard viewModel.currentPhotoID == photo.id,
                      viewModel.currentPhoto?.fileURL == url else { return }
                viewModel.installCachedPreview(cachedPreview, for: photo.id, sourceURL: url)
            }
        }
        await MainActor.run {
            viewModel.registerVisibleImageRequest(at: url, maxPixelSize: previewPixelSize)
        }
        let result: (NSImage?, Bool)
        if let sufficient = ThumbnailCache.shared.sufficientPreview(url: url, targetPixelSize: previewPixelSize) {
            result = (sufficient, true)
        } else {
            result = await viewModel.loadImageWithProgress(
                at: url,
                maxPixelSize: previewPixelSize,
                onProgress: { @MainActor progress in
                    viewModel.loadProgress = progress
                }
            )
        }

        // `.task(id:)` cancels stale work, but a shared decode can still
        // finish after that cancellation. Never publish an image for a photo
        // that is no longer selected.
        guard !Task.isCancelled,
              viewModel.currentPhotoID == photo.id,
              viewModel.currentPhoto?.fileURL == url else { return }

        await MainActor.run {
            if let image = result.0 {
                let revealAnimation = viewModel.initialAppear
                    ? Animations.imageReveal
                    : Animations.photoNavigation
                let animation = sharedTransition?.isFlying == true
                    ? nil : Animations.resolved(revealAnimation, reduceMotion: reduceMotion)
                withAnimation(animation) {
                    // A higher-resolution replacement for the same photo
                    // should retain the user's zoom and pan. New selections
                    // still reset in the same transition that swaps bitmaps.
                    if !isRefiningCurrentPhoto && !installedCachedPreview {
                        viewModel.handlePhotoChanged()
                    }
                    viewModel.loadedImage = image
                    viewModel.loadedImagePhotoID = photo.id
                    viewModel.loadedImageSourceURL = url
                    viewModel.loadProgress = 1.0
                }
            } else {
                sharedTransition?.markDestinationLoadFailed(photoID: photo.id)
                // A usable cached rendition is a better fallback than an
                // empty failure canvas. Only show the retry state when this
                // photo has no visible pixels at all.
                if viewModel.loadedImagePhotoID != photo.id || viewModel.loadedImageSourceURL != url {
                    viewModel.handlePhotoChanged()
                    viewModel.loadedImage = nil
                    viewModel.loadedImagePhotoID = nil
                    viewModel.loadedImageSourceURL = nil
                    viewModel.loadFailed = true
                }
            }
        }

        // 预加载邻居
        guard !Task.isCancelled, viewModel.currentPhotoID == photo.id else { return }
        viewModel.prefetchNeighborImages()
    }

    /// Initial presentation only fades the image. User navigation uses a
    /// clearly directional asymmetric slide: the incoming photo travels from
    /// the selected side while the prior photo exits the opposite side.
    var photoTransition: AnyTransition {
        guard !viewModel.initialAppear else { return .opacity }

        return .asymmetric(
            insertion: .opacity.combined(
                with: .offset(x: horizontalOffset(for: viewModel.navTransitionEdge))
            ),
            removal: .opacity.combined(
                with: .offset(x: horizontalOffset(for: viewModel.navTransitionRemovalEdge))
            )
        )
    }

    func horizontalOffset(for edge: Edge) -> CGFloat {
        switch edge {
        case .leading:
            return -96
        case .trailing:
            return 96
        default:
            return 0
        }
    }
}

