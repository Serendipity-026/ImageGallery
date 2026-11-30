//
//  PhotoDetailViewModel.swift
//  ImageGallery
//
//  Observable state and business actions for the large-photo viewer.
//


import AppKit
import CoreGraphics
import Foundation
import SwiftUI

/// 大图查看页业务状态
@MainActor
@Observable
final class PhotoDetailViewModel {
    // MARK: - Snapshot
    var photos: [Photo]
    /// 当前索引 (由 PhotoDetailView @Binding 写入)
    var currentIndex: Int = 0

    // MARK: - 缩放
    var zoomState = ZoomState()
    var containerSize: CGSize = .zero
    var imageDisplaySize: CGSize = .zero
    /// 滚轮 zoom-to-cursor 坐标转换基准。
    var imageGlobalFrame: CGRect = .zero
    /// Pan 边界缓存。
    var panBounds: CGSize = .zero

    // MARK: - 加载
    var loadedImage: NSImage?
    /// The photo represented by `loadedImage`; avoids showing a prior photo
    /// while the current preview is loading.
    var loadedImagePhotoID: UUID?
    /// A relink preserves a photo record but replaces the pixels it should
    /// display. Track the source independently so the rendered image cannot
    /// outlive its file URL.
    var loadedImageSourceURL: URL?
    var loadFailed = false
    var loadProgress: Double = 0
    /// The current display needs a sharper preview than the grid, but it is
    /// still bounded so rapidly browsing a large library remains predictable.
    var viewerPreviewPixelSize: CGFloat = PhotoViewerImageRequest.maxPixelSize
    /// Retry token that forces the loading task to rerun.
    var retryNonce: Int = 0
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
    @ObservationIgnored private(set) var prefetchedNeighborURLs: [URL] = []
    @ObservationIgnored private var prefetchedNeighborRequests: [(url: URL, pixelSize: CGFloat)] = []
    /// The last intentional navigation direction chooses which adjacent
    /// previews enter the shared loader first. This matters during fast
    /// keyboard browsing: the likely next frame should win over the photo
    /// behind the user.
    @ObservationIgnored private var neighborPrefetchDirection = 1
    @ObservationIgnored private(set) var visibleImageRequestURL: URL?
    @ObservationIgnored private var visibleImageRequestPixelSize: CGFloat?
    @ObservationIgnored var bottomChromeTask: Task<Void, Never>?
    /// .task(id:) Equatable 包装
    struct LoadTaskKey: Equatable {
        let photoID: UUID?
        /// A relink can preserve the database record while replacing the
        /// underlying image. Include the source in task identity so Viewer
        /// pixels never outlive the file that its controls now describe.
        let sourceURL: URL?
        let retryNonce: Int
        /// Re-request the displayed preview when a larger viewer needs more pixels.
        let previewPixelSize: Int
    }

    struct RenderedImageKey: Hashable {
        let photoID: UUID
        let sourceURL: URL
    }

    // MARK: - 翻页过渡
    var navTransitionEdge: Edge = .leading
    var navTransitionRemovalEdge: Edge = .trailing
    /// Trackpad swipe NSEvent monitor.
    var navSwipeMonitor: Any? = nil
    /// One trackpad swipe is a *stream* of scroll-wheel events. Commit a single
    /// navigation per gesture, and re-arm only after the wheel has been quiet.
    var isSwipeCooling = false
    var swipeRearmTask: Task<Void, Never>?

    // MARK: - UI 状态
    /// Main chrome visibility.
    var isChromeVisible = true
    /// I 键 / ⓘ 按钮 toggle
    var isInspectorOpen = false
    /// 默认隐藏, 鼠标靠底部淡入。
    var isBottomVisible = false
    /// Prevents the temporary hide task from dismissing the counter while hovered.
    var isBottomVisibleDueToHover = false
    /// Short-lived scale feedback shown after an explicit zoom action.
    var zoomFeedbackText: String?
    @ObservationIgnored var zoomFeedbackTask: Task<Void, Never>?
    /// 左侧 chevron hover
    var isHoveringLeft = false
    /// 右侧 chevron hover
    var isHoveringRight = false
    /// First-entry fade state.
    var initialAppear = true

    // MARK: - Init
    init(photos: [Photo]) {
        self.photos = photos
    }

    // MARK: - 派生 (computed)
    /// 当前 photo
    var currentPhoto: Photo? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }

    /// 是否能上一张
    var canPrev: Bool { currentIndex > 0 }

    /// 是否能下一张
    var canNext: Bool { currentIndex < photos.count - 1 }

    /// 当前 photo 的 ID (for .task id:)
    var currentPhotoID: UUID? { currentPhoto?.id }

    var loadedImageRenderKey: RenderedImageKey? {
        guard let photoID = loadedImagePhotoID,
              let sourceURL = loadedImageSourceURL else { return nil }
        return RenderedImageKey(photoID: photoID, sourceURL: sourceURL)
    }
}

// MARK: - Actions
extension PhotoDetailViewModel {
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
        loadProgress = 0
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
        loadProgress = max(loadProgress, 0.15)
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

    /// Reconciles zoom geometry in the same layout pass as a viewport resize.
    /// Window and split-view resizing are direct manipulation, so this clamps
    /// without an additional animation that would visibly lag behind the pane.
    func updateViewportSize(_ size: CGSize) {
        containerSize = size
        let requestedPreviewPixelSize = PhotoViewerImageRequest.maxPixelSize(for: size)
        if viewerPreviewPixelSize != requestedPreviewPixelSize {
            viewerPreviewPixelSize = requestedPreviewPixelSize
        }
        guard let loadedImage else {
            if zoomState.mode == .fit {
                zoomState.panOffset = .zero
            }
            return
        }

        let displayScale = ZoomController.displayScale(
            for: zoomState,
            intrinsicSize: loadedImage.size,
            containerSize: size
        )
        let displayedSize = ZoomController.displayedImageSize(
            intrinsicSize: loadedImage.size,
            containerSize: size,
            displayScale: displayScale
        )
        imageDisplaySize = displayedSize
        zoomState.panOffset = ZoomController.clampPan(
            offset: zoomState.panOffset,
            imageDisplaySize: displayedSize,
            containerSize: size,
            zoomScale: displayScale
        )
    }

    /// 上一张。
    func preparePreviousTransition() {
        // Previous content enters from the leading edge while the current
        // photo leaves toward the trailing edge.
        initialAppear = false
        navTransitionEdge = .leading
        navTransitionRemovalEdge = .trailing
        neighborPrefetchDirection = -1
    }

    /// 下一张。
    func prepareNextTransition() {
        // Next content enters from the trailing edge while the current photo
        // leaves toward the leading edge.
        initialAppear = false
        navTransitionEdge = .trailing
        navTransitionRemovalEdge = .leading
        neighborPrefetchDirection = 1
    }

    /// A relink refreshes the pixels for the same photo; it is not spatial
    /// navigation. Fade the replacement so it does not inherit the previous
    /// next/previous slide direction.
    func prepareSourceRefreshTransition() {
        initialAppear = true
    }

    /// Inspector toggle
    func toggleInspector() {
        isInspectorOpen.toggle()
    }

    /// Inspector open
    func openInspector() {
        isInspectorOpen = true
    }

    /// 重置 zoom 到 fit
    func resetZoom() {
        ZoomController.setMode(.fit, state: &zoomState)
        presentZoomFeedback()
    }

    /// 放大一步。
    func zoomIn() {
        let newScale = min(currentDisplayScale * 1.25, ZoomController.maxScale)
        ZoomController.setMode(.custom, state: &zoomState, customScale: newScale)
        zoomState.lastScale = zoomState.scale
        presentZoomFeedback()
    }

    /// 缩小一步, 接近 1x 时回到 fit。
    func zoomOut() {
        let newScale = max(currentDisplayScale / 1.25, ZoomController.minScale)
        if newScale <= ZoomController.minScale + 0.01 {
            ZoomController.setMode(.fit, state: &zoomState)
        } else {
            ZoomController.setMode(.custom, state: &zoomState, customScale: newScale)
            zoomState.lastScale = zoomState.scale
        }
        presentZoomFeedback()
    }

    /// 切到预览图的 1:1 显示倍率；不会请求相机原图。
    func actualSize() {
        ZoomController.setMode(.actualSize, state: &zoomState)
        presentZoomFeedback()
    }

    /// Z 键 fit ↔ actualSize 切换
    func toggleZoomFitActualSize() {
        ZoomController.toggleFitActualSize(state: &zoomState)
        presentZoomFeedback()
    }

    /// 切下一张时重置 zoom state (保留 mode, 清 pan)
    func handlePhotoChanged() {
        ZoomController.resetForNewPhoto(
            state: &zoomState,
            containerSize: containerSize,
            imageDisplaySize: imageDisplaySize
        )
    }

    /// Starts a new viewer selection without allowing previews from the prior
    /// selection to keep competing for decode capacity while the replacement
    /// image is loading. Clear stale pixels synchronously as well: SwiftUI
    /// schedules the replacement `.task` after state propagation, so waiting
    /// for that task leaves one render pass where the title has advanced but
    /// the previous photograph can still be visible.
    func beginPhotoChange() {
        cancelVisibleImageRequest()
        cancelPrefetch()

        guard let currentPhotoID else {
            loadedImage = nil
            loadedImagePhotoID = nil
            loadedImageSourceURL = nil
            loadFailed = false
            loadProgress = 0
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
        cancelVisibleImageRequest()
        cancelPrefetch()
    }

    /// Shows the counter briefly after navigation, cancelling the previous hide task.
    func revealBottomChromeTemporarily() {
        bottomChromeTask?.cancel()
        isBottomVisible = true
        bottomChromeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled, let self, !self.isBottomVisibleDueToHover else { return }
            self.isBottomVisible = false
        }
    }

    func cancelBottomChromeTask() {
        bottomChromeTask?.cancel()
        bottomChromeTask = nil
    }

    func cancelZoomFeedbackTask() {
        zoomFeedbackTask?.cancel()
        zoomFeedbackTask = nil
        zoomFeedbackText = nil
    }

    private func presentZoomFeedback() {
        zoomFeedbackTask?.cancel()
        zoomFeedbackText = zoomState.percentText
        zoomFeedbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.zoomFeedbackText = nil
        }
    }

    private var currentDisplayScale: CGFloat {
        let intrinsicSize = loadedImage?.size ?? currentPhoto.map {
            CGSize(width: $0.width, height: $0.height)
        } ?? .zero
        return ZoomController.displayScale(
            for: zoomState,
            intrinsicSize: intrinsicSize,
            containerSize: containerSize
        )
    }
}

// MARK: - Loading + Prefetch
extension PhotoDetailViewModel {
    /// 加载大图。
    /// - Returns: (NSImage?, Bool) — succeeded=false 时 img 为 nil
    func loadImageWithProgress(
        at url: URL,
        maxPixelSize: CGFloat,
        priority: ThumbnailRequestPriority = .visible,
        onProgress: @escaping (Double) -> Void
    ) async -> (NSImage?, Bool) {
        let image = await ImageLoader.loadImageAsync(
            at: url,
            maxPixelSize: maxPixelSize,
            priority: priority,
            usesDiskCache: maxPixelSize <= PhotoViewerImageRequest.maxPixelSize
        )
        guard !Task.isCancelled, let image else { return (nil, false) }
        onProgress(0.5)
        return (image, true)
    }

    /// 后台预加载相邻大图进 ThumbnailCache。只保留一个可取消任务，避免快速切图时堆积解码。
    func prefetchNeighborImages() {
        cancelPrefetch()
        let offsets = neighborPrefetchDirection < 0
            ? [-1, -2, 1, 2]
            : [1, 2, -1, -2]
        let candidates = offsets
            .map { currentIndex + $0 }
            .filter { photos.indices.contains($0) }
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
                _ = await self.loadImageWithProgress(
                    at: request.url,
                    maxPixelSize: request.pixelSize,
                    priority: .prefetch,
                    onProgress: { _ in }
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

// MARK: - Trackpad Swipe
extension PhotoDetailViewModel {
    /// 设置 trackpad swipe monitor (NSEvent local monitor)
    func setupSwipeMonitor(
        onPrevious: @escaping @MainActor () -> Void,
        onNext: @escaping @MainActor () -> Void
    ) {
        // 1.5x deltaX 阈值。
        let swipeThreshold: CGFloat = 1.5
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            // deltaX 正负判断方向 (macOS: 右滑 = 正)
            let deltaX = event.scrollingDeltaX
            let deltaY = event.scrollingDeltaY
            guard abs(deltaX) > swipeThreshold,
                  abs(deltaX) > abs(deltaY) else { return event }
            Task { @MainActor in
                self?.consumeSwipe(
                    deltaX: deltaX,
                    onPrevious: onPrevious,
                    onNext: onNext
                )
            }
            return event
        }
        navSwipeMonitor = monitor
    }

    /// A single gesture must move exactly one photo. Every wheel event extends
    /// the quiet timer, so a continuous two-finger swipe (or one synthesized
    /// scroll split into begin/end phases) cannot skip several photos.
    @MainActor
    private func consumeSwipe(
        deltaX: CGFloat,
        onPrevious: @escaping @MainActor () -> Void,
        onNext: @escaping @MainActor () -> Void
    ) {
        swipeRearmTask?.cancel()
        swipeRearmTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            self?.isSwipeCooling = false
            self?.swipeRearmTask = nil
        }
        guard !isSwipeCooling, zoomState.mode == .fit else { return }
        isSwipeCooling = true
        if deltaX > 0 {
            onPrevious()
        } else {
            onNext()
        }
    }

    /// 拆除 swipe monitor
    func teardownSwipeMonitor() {
        if let monitor = navSwipeMonitor {
            NSEvent.removeMonitor(monitor)
            navSwipeMonitor = nil
        }
        swipeRearmTask?.cancel()
        swipeRearmTask = nil
        isSwipeCooling = false
    }
}
