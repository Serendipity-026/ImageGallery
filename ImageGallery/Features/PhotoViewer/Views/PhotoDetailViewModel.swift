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
    var loadFailed = false
    var loadProgress: Double = 0
    /// Retry token that forces the loading task to rerun.
    var retryNonce: Int = 0
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
    @ObservationIgnored private(set) var prefetchedNeighborURLs: [URL] = []
    @ObservationIgnored private(set) var visibleImageRequestURL: URL?
    @ObservationIgnored var bottomChromeTask: Task<Void, Never>?
    /// .task(id:) Equatable 包装
    struct LoadTaskKey: Equatable {
        let photoID: UUID?
        let retryNonce: Int
    }

    // MARK: - 翻页过渡
    var navTransitionEdge: Edge = .leading
    var navTransitionRemovalEdge: Edge = .trailing
    /// Trackpad swipe NSEvent monitor.
    var navSwipeMonitor: Any? = nil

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
}

// MARK: - Actions
extension PhotoDetailViewModel {
    /// Starts loading a replacement preview without blanking the currently
    /// rendered frame. The old frame remains a visual continuity buffer until
    /// the new decode is ready; stale-task guards still prevent it from being
    /// published for the wrong photo.
    func prepareImageLoad(for photoID: UUID) {
        guard loadedImagePhotoID != photoID else { return }
        loadFailed = false
        loadProgress = 0
    }

    /// Registers the exact viewer preview request so a rapid selection change
    /// can release it before the detached ImageIO work begins.
    func registerVisibleImageRequest(at url: URL) {
        visibleImageRequestURL = url
    }

    /// Reconciles zoom geometry in the same layout pass as a viewport resize.
    /// Window and split-view resizing are direct manipulation, so this clamps
    /// without an additional animation that would visibly lag behind the pane.
    func updateViewportSize(_ size: CGSize) {
        containerSize = size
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
    }

    /// 下一张。
    func prepareNextTransition() {
        // Next content enters from the trailing edge while the current photo
        // leaves toward the leading edge.
        initialAppear = false
        navTransitionEdge = .trailing
        navTransitionRemovalEdge = .leading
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
    /// image is loading. Keep the rendered zoom state intact until that
    /// replacement arrives, so the continuity frame does not jump in place.
    func beginPhotoChange() {
        cancelVisibleImageRequest()
        cancelPrefetch()
    }

    /// Refreshes the caller's photo snapshot without disturbing the current
    /// frame when it still represents the same photo. Metadata changes such
    /// as a favorite or tag update should not reset a user's zoomed position.
    func updatePhotosSnapshot(_ newPhotos: [Photo]) {
        let previousPhotoID = currentPhotoID
        photos = newPhotos
        if currentPhotoID != previousPhotoID {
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
            usesDiskCache: false
        )
        guard !Task.isCancelled, let image else { return (nil, false) }
        onProgress(0.5)
        return (image, true)
    }

    /// 后台预加载相邻大图进 ThumbnailCache。只保留一个可取消任务，避免快速切图时堆积解码。
    func prefetchNeighborImages() {
        cancelPrefetch()
        let candidates = [currentIndex - 1, currentIndex + 1]
            .filter { photos.indices.contains($0) }
            .map { photos[$0].fileURL }
        guard !candidates.isEmpty else {
            return
        }
        prefetchedNeighborURLs = candidates
        prefetchTask = Task { @MainActor [weak self, candidates] in
            guard let self else { return }
            for url in candidates {
                guard !Task.isCancelled else { return }
                if ThumbnailCache.shared.get(url: url, maxPixelSize: PhotoViewerImageRequest.maxPixelSize) != nil { continue }
                _ = await self.loadImageWithProgress(
                    at: url,
                    maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
                    priority: .prefetch,
                    onProgress: { _ in }
                )
            }
        }
    }

    func cancelPrefetch() {
        prefetchTask?.cancel()
        prefetchTask = nil
        let requests = prefetchedNeighborURLs
        prefetchedNeighborURLs = []
        for url in requests {
            // Viewer previews deliberately bypass the persistent thumbnail
            // cache, so their request key differs from grid prefetches.
            ImageLoader.cancelThumbnailPrefetch(
                at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
                usesDiskCache: false
            )
        }
    }

    private func cancelVisibleImageRequest() {
        guard let url = visibleImageRequestURL else { return }
        visibleImageRequestURL = nil
        ImageLoader.cancelVisibleThumbnailRequest(
            at: url,
            maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
            usesDiskCache: false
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
            if abs(deltaX) > swipeThreshold,
               abs(deltaX) > abs(deltaY),
               self?.zoomState.mode == .fit {
                Task { @MainActor in
                    if deltaX > 0 {
                        onPrevious()
                    } else {
                        onNext()
                    }
                }
            }
            return event
        }
        navSwipeMonitor = monitor
    }

    /// 拆除 swipe monitor
    func teardownSwipeMonitor() {
        if let monitor = navSwipeMonitor {
            NSEvent.removeMonitor(monitor)
            navSwipeMonitor = nil
        }
    }
}
