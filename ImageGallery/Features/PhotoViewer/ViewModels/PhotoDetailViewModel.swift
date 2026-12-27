//
//  PhotoDetailViewModel.swift
//  ImageGallery
//
//  Observable state and derived identity for the large-photo viewer.
//
//  Image loading, zoom, chrome, and trackpad-swipe behavior live in focused
//  extension files next to this one.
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
    /// Only a viewer-sized decode can take over from the shared transition.
    var hasFinalPreview = false
    /// The current display needs a sharper preview than the grid, but it is
    /// still bounded so rapidly browsing a large library remains predictable.
    var viewerPreviewPixelSize: CGFloat = PhotoViewerImageRequest.maxPixelSize
    @ObservationIgnored var previewResizeTask: Task<Void, Never>?
    /// Retry token that forces the loading task to rerun.
    var retryNonce: Int = 0
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
    @ObservationIgnored var prefetchedNeighborURLs: [URL] = []
    @ObservationIgnored var prefetchedNeighborRequests: [(url: URL, pixelSize: CGFloat)] = []
    /// The last intentional navigation direction chooses which adjacent
    /// previews enter the shared loader first. This matters during fast
    /// keyboard browsing: the likely next frame should win over the photo
    /// behind the user.
    @ObservationIgnored var neighborPrefetchDirection = 1
    @ObservationIgnored var visibleImageRequestURL: URL?
    @ObservationIgnored var visibleImageRequestPixelSize: CGFloat?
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
    var isZoomFeedbackVisible = false
    var zoomFeedbackText: String? {
        isZoomFeedbackVisible ? zoomState.percentText : nil
    }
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
