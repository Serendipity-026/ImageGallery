//
//  PhotoDetailViewModel.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  @Observable 业务状态 (替代 ImmersivePhotoView 18 @State)
//
//  搬迁来源:
//    - ImmersivePhotoView.swift 18 @State
//    - ImmersivePhotoView+ZoomAndLoad.swift
//      loadImageWithProgress (L107-215) + prefetchNeighborImages (L222-243)
//    - ImmersivePhotoView+Navigation.swift canPrev / canNext
//
//  设计: @Observable + @MainActor (跟 ContentViewModel 范式一致)
//    V6.448.1 stub 阶段误用 ObservableObject, 导致本机编译报
//    "Type 'PhotoDetailViewModel' does not conform to protocol 'ObservableObject'"
//    V6.451 切回项目标准 @Observable 范式
//
//  关键决策 (Q4=A): let photos: [Photo] init 注入 (snapshot)
//  关键决策 (Q1=A): 底部 nav 默认隐藏 + 鼠标靠底部淡入
//
//  兼容性保证:
//    - V6.95.11: 1x = fit, 8x = max
//    - V6.96.15: 收藏/评分回调 (父 view 通过 callback 注入)
//    - V6.435 P0.1: 翻页过渡方向
    //    - P0 stability: 可取消的相邻大图预加载 (prefetchNeighborImages)
//    - V6.435 P1.8: trackpad swipe monitor (NSEvent local monitor)
//    - V6.435 P2.11/12: 缩放边界 + pan clamp (在 ZoomController)
//    - V6.440: imageGlobalFrame
//    - V6.433: 浮岛 auto-hide 移除 (Q1=A 推翻)
//


import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import os  // V6.458.6 (P3 fix): Logger.imageIO 记 loadImageWithProgress 失败

/// 大图查看页业务状态
/// 替代 ImmersivePhotoView 18 @State, 字段 1:1 搬迁
@MainActor
@Observable
final class PhotoDetailViewModel {
    // MARK: - Snapshot (Q4=A: init 注入, V6.459 改 var 跟 caller photos 变化同步)
    var photos: [Photo]
    /// 当前索引 (由 PhotoDetailView @Binding 写入)
    var currentIndex: Int = 0

    // MARK: - 缩放
    var zoomState = ZoomState()
    var containerSize: CGSize = .zero
    var imageDisplaySize: CGSize = .zero
    /// V6.440 imageGlobalFrame — 滚轮 zoom-to-cursor 坐标转换基准
    var imageGlobalFrame: CGRect = .zero
    /// V6.435 P2.12 pan 边界 — 缓存图像显示尺寸
    var panBounds: CGSize = .zero

    // MARK: - 加载
    var loadedImage: NSImage?
    var loadFailed = false
    var loadProgress: Double = 0
    /// V6.95.40 fix: retryNonce — retry 按钮触发 .task 重跑
    var retryNonce: Int = 0
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
    /// .task(id:) Equatable 包装
    struct LoadTaskKey: Equatable {
        let photoID: UUID?
        let retryNonce: Int
    }

    // MARK: - 翻页过渡
    var navTransitionEdge: Edge = .leading
    var navTransitionRemovalEdge: Edge = .trailing
    /// V6.435 P1.8: trackpad swipe NSEvent monitor
    var navSwipeMonitor: Any? = nil

    // MARK: - UI 状态
    /// V6.433 保留 (虽 auto-hide 移除, 字段保留兼容)
    var isChromeVisible = true
    /// I 键 / ⓘ 按钮 toggle
    var isInspectorOpen = false
    /// Q1=A: 默认隐藏, 鼠标靠底部淡入
    var isBottomVisible = false
    /// 左侧 chevron hover
    var isHoveringLeft = false
    /// 右侧 chevron hover
    var isHoveringRight = false
    /// V6.95.1 follow-up-5: 首次进入淡入
    var initialAppear = true

    // MARK: - Init (Q4=A snapshot 注入)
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
    /// 上一张 — V6.435 P0.1 翻页过渡方向
    func goPrev() {
        guard canPrev else { return }
        // V6.P2.3: 任何用户主动切图 (chevron / 键盘 / 缩略图) → 关 initialAppear, 之后走完整 .move slide
        //   首次系统渲染初始 photo 不算 "用户主动切图", 所以保留 initialAppear = true 在 viewModel 初始化时
        //   现在用户一动手: initialAppear = false, 下次 .transition 走 .move
        initialAppear = false
        navTransitionEdge = .trailing
        navTransitionRemovalEdge = .leading
        currentIndex -= 1
    }

    /// 下一张 — V6.435 P0.1
    func goNext() {
        guard canNext else { return }
        // V6.P2.3: 同 goPrev, 切图即关 initialAppear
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
}

// MARK: - Loading + Prefetch (搬迁 +ZoomAndLoad.swift)
extension PhotoDetailViewModel {
    /// 加载大图 (V6.95.53 + V6.359 范式)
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
            // V6.458.6 (P3 fix, 2026-07-06): ImageIO 失败时记 url — PhotoDetail 大图加载失败
            //   跟 ImageLoader.swift 同样修法 (同根因), 这里是大图版本, maxPixelSize 通常 4000-8000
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

    // V6.166.34 (P0 Swift 6 actor 修复, 2026-07-07): detached task 用 nonisolated logger
    //   Logger.imageIO 是 @MainActor class 的 static let, 在 main-actor class 下被推断为 main-actor isolated
    //   Task.detached closure 跑 background, 访问 main-actor 静态属性 Swift 6 严格拒绝
    //   修: 加 fileprivate nonisolated static logger, 专供 background task 用
    //   0 行为变化: subsystem + category 都跟原 Logger.imageIO 一致
    // V6.460+ 收口 (2026-07-07): Log.subsystem 是 `nonisolated static let` (Log.swift:33), 不再需要 hardcode
    //   V6.166.34.4 当时 hardcode 是因为 log class 静态属性在 main-actor class scope 推断挑战;
    //   改用 Log.subsystem 后真值仍是同一字符串, 仍走单一真相源 → 防止跟 PRODUCT_BUNDLE_IDENTIFIER 脱节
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

// MARK: - Trackpad swipe (V6.435 P1.8)
extension PhotoDetailViewModel {
    /// 设置 trackpad swipe monitor (NSEvent local monitor)
    func setupSwipeMonitor() {
        // 1.5x deltaX 阈值 (V6.435 P1.8)
        let swipeThreshold: CGFloat = 1.5
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            // deltaX 正负判断方向 (macOS: 右滑 = 正)
            let deltaX = event.scrollingDeltaX
            if abs(deltaX) > swipeThreshold {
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
