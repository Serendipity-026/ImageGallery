//
//  PhotoDetailViewModel.swift
//  ImageGallery
//
//  Observable state and business actions for the large-photo viewer.
//


import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import os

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
    var loadFailed = false
    var loadProgress: Double = 0
    /// Retry token that forces the loading task to rerun.
    var retryNonce: Int = 0
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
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
    /// 上一张。
    func goPrev() {
        guard canPrev else { return }
        // User-driven navigation should use the full slide transition after the initial fade.
        initialAppear = false
        navTransitionEdge = .trailing
        navTransitionRemovalEdge = .leading
        currentIndex -= 1
    }

    /// 下一张。
    func goNext() {
        guard canNext else { return }
        initialAppear = false
        navTransitionEdge = .leading
        navTransitionRemovalEdge = .trailing
        currentIndex += 1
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
    }

    /// 放大一步。
    func zoomIn() {
        let newScale = min(zoomState.scale * 1.25, ZoomController.maxScale)
        ZoomController.setMode(.custom, state: &zoomState, customScale: newScale)
        zoomState.lastScale = zoomState.scale
    }

    /// 缩小一步, 接近 1x 时回到 fit。
    func zoomOut() {
        let newScale = max(zoomState.scale / 1.25, ZoomController.minScale)
        if newScale <= ZoomController.minScale + 0.01 {
            ZoomController.setMode(.fit, state: &zoomState)
        } else {
            ZoomController.setMode(.custom, state: &zoomState, customScale: newScale)
            zoomState.lastScale = zoomState.scale
        }
    }

    /// 切到 100% 实际大小。
    func actualSize() {
        ZoomController.setMode(.actualSize, state: &zoomState)
    }

    /// Z 键 fit ↔ actualSize 切换
    func toggleZoomFitActualSize() {
        ZoomController.toggleFitActualSize(state: &zoomState)
    }

    /// 切下一张时重置 zoom state (保留 mode, 清 pan)
    func handlePhotoChanged() {
        ZoomController.resetForNewPhoto(
            state: &zoomState,
            containerSize: containerSize,
            imageDisplaySize: imageDisplaySize
        )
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
}

// MARK: - Loading + Prefetch
extension PhotoDetailViewModel {
    /// 加载大图。
    /// - Returns: (NSImage?, Bool) — succeeded=false 时 img 为 nil
    func loadImageWithProgress(
        at url: URL,
        maxPixelSize: CGFloat,
        onProgress: @escaping (Double) -> Void
    ) async -> (NSImage?, Bool) {
        // 缓存命中立即返回
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return (cached, true)
        }
        let decoded: (image: NSImage, cost: Int)? = await Task.detached(priority: .userInitiated) {
            try? Task.checkCancellation()
            guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                Self.backgroundImageIOLogger.error("PhotoDetailViewModel.loadImageWithProgress: CGImageSourceCreateWithURL 失败, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
                Self.backgroundImageIOLogger.error("PhotoDetailViewModel.loadImageWithProgress: CGImageSourceCreateThumbnailAtIndex 失败, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
                return nil
            }
            let size = NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
            let image = NSImage(cgImage: cgImage, size: size)
            let cost = cgImage.width * cgImage.height * 4
            return (image, cost)
        }.value
        onProgress(0.5)
        guard let decoded else { return (nil, false) }
        ThumbnailCache.shared.set(decoded.image, url: url, maxPixelSize: maxPixelSize, cost: decoded.cost)
        return (decoded.image, true)
    }

    // Detached image decoding needs a nonisolated logger.
    fileprivate nonisolated static let backgroundImageIOLogger = Logger(subsystem: Log.subsystem, category: "imageIO")

    /// 后台预加载相邻大图进 ThumbnailCache。只保留一个可取消任务，避免快速切图时堆积解码。
    func prefetchNeighborImages() {
        prefetchTask?.cancel()
        let candidates = [currentIndex - 1, currentIndex + 1]
            .filter { photos.indices.contains($0) }
            .map { photos[$0].fileURL }
        guard !candidates.isEmpty else {
            prefetchTask = nil
            return
        }
        prefetchTask = Task { @MainActor [weak self, candidates] in
            guard let self else { return }
            for url in candidates {
                guard !Task.isCancelled else { return }
                if ThumbnailCache.shared.get(url: url, maxPixelSize: 4000) != nil { continue }
                _ = await self.loadImageWithProgress(
                    at: url,
                    maxPixelSize: 4000,
                    onProgress: { _ in }
                )
            }
        }
    }

    func cancelPrefetch() {
        prefetchTask?.cancel()
        prefetchTask = nil
    }
}

// MARK: - Trackpad Swipe
extension PhotoDetailViewModel {
    /// 设置 trackpad swipe monitor (NSEvent local monitor)
    func setupSwipeMonitor() {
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
                        self?.goPrev()
                    } else {
                        self?.goNext()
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
