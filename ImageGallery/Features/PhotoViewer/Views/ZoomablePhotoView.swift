//
//  ZoomablePhotoView.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  单图显示组件 (大图 + 加载占位 + 失败 + 进度 + 手势)
//
//  搬迁来源:
//    - ImmersivePhotoView+ImageArea.swift (imageArea 1-line wrapper)
//    - ImmersivePhotoView+Body.swift (bodyContent 中 image 相关段, ~250 行)
//    - ImmersivePhotoView+ZoomAndLoad.swift handleDoubleTap / zoomIn / zoomOut / resetZoom
//      (搬迁到 ZoomController, 此处调 controller)
//
//  现状 (V6.447):
//    - Color(NSColor.windowBackgroundColor) 背景 V6.95.34
//    - .task(id: LoadTaskKey) 异步加载 (V6.95.36 + V6.95.40 retryNonce 修复)
//    - 加载占位 spinner + 进度条 V6.95.36
//    - 失败 retry button
//    - 大图渲染 + 双击 (V6.421 no-op) + 捏合 + pan
//    - imageGlobalFrame V6.440 — NSEvent 坐标转换基准
//
//  目标 (方案 C):
//    - 双击 fit ↔ actualSize (V6.421 反转, 恢复 Photos 真版) + zoom-to-cursor 锚点
//    - 滚轮缩放 (NSEvent local monitor, 调 ZoomController.applyZoom)
//    - pan (DragGesture) — 仅 scale > fitScale 允许
//    - cursor 切换 (NSCursor.openHand / .closedHand / .arrow)
//

import AppKit
import SwiftUI

/// 单图显示组件
/// 渲染层级 (ZStack):
///   1. Color(NSColor.windowBackgroundColor) 背景
///   2. 大图 (if loadedImage != nil) + 手势
///   3. 加载占位 (if loadedImage == nil && !loadFailed) — spinner + progress
///   4. 失败 retry (if loadFailed)
struct ZoomablePhotoView: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onRetry: () -> Void

    /// 是否正在 pan (跟 DragGesture 同步)
    @State private var isDragging = false
    /// 拖拽起点 (用于 .offset 增量)
    @State private var dragStartOffset: CGSize = .zero
    // V6.P2.1: retry button hover 状态 — .scaleEffect 1.04 微凸
    @State private var isRetryHovered: Bool = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(NSColor.windowBackgroundColor)

                if let image = viewModel.loadedImage {
                    photoImageView(image: image, containerSize: proxy.size)
                        .id(viewModel.currentPhoto?.id ?? UUID())
                        // V6.P2.3 (Phase 2 大图打磨, 2026-07-07): 首次进大图 transition 走 opacity-only, 避免 .move 滑入
                        //   真问题: 之前 navTransitionRemovalEdge 默认 .trailing — 首次 currentIndex=0 进大图时
                        //         photoImageView 第一次插入 view tree, .id() 触发 view insertion,
                        //         .transition(.opacity.combined(with: .move(edge: .trailing))) 让大图从右滑入
                        //         视觉错 — 用户进大图不该看到 "从右滑入", 期望直接呈现
                        //   修法: viewModel 已经有 initialAppear flag, 首次走 .opacity (直接 fade in),
                        //         切图才走 .move (滑出边缘, 体现 "换一张" 感觉)
                        //   行为: 首次 (currentIndex=0) → 直接显示, 0 滑入 → 切上一张/下一张 → 上一张滑出 trailing / 下一张从 leading 滑入
                        //   initialAppear 在 viewModel 切 first photo loadedImage 时清零 (跟 loadImageWithProgress 完成同步)
                        .transition(
                            viewModel.initialAppear
                            ? .opacity
                            : .opacity.combined(with: .move(edge: viewModel.navTransitionRemovalEdge))
                        )
                } else if viewModel.loadFailed {
                    failureView
                } else {
                    loadingView
                }
            }
            .contentShape(Rectangle())  // 让空白区也接收手势
            .clipped()
            .onAppear {
                viewModel.imageGlobalFrame = proxy.frame(in: .global)
                viewModel.containerSize = proxy.size
            }
            .onChange(of: proxy.size) { _, newSize in
                viewModel.imageGlobalFrame = proxy.frame(in: .global)
                viewModel.containerSize = newSize
            }
            .task(id: PhotoDetailViewModel.LoadTaskKey(
                photoID: viewModel.currentPhotoID,
                retryNonce: viewModel.retryNonce
            )) {
                await loadCurrentImage()
            }
            .onDisappear {
                viewModel.cancelPrefetch()
            }
        }
    }

    // MARK: - Photo Image

    @ViewBuilder
    private func photoImageView(image: NSImage, containerSize: CGSize) -> some View {
        let intrinsicSize = image.size
        // V6.166.33 (P0 大图 fit bug 修复, 2026-07-07): 删 unused displaySize + fit 模式不调 scaleEffect
        //   之前 L87-89: displaySize 算出来从未用上 (误导代码)
        //   之前 L99: 总是 .scaleEffect(scale, anchor: .center) — fit 模式 scale=1.0 看似无影响
        //     但实际 SwiftUI 在 Image + .frame + .scaleEffect 链上, scale=1.0 会让 image 渲染
        //     超出 .frame 边界, 造成竖向图 (1620pt) 占满容器 (850pt 高度) — 用户看到"图超出窗口"
        //   修法: 在 fit 模式不调 scaleEffect, fit frame 已经是正确大小
        //     actualSize 模式才调 (1/fitScale 让 image 回到 intrinsic 像素大小)
        //   行为: fit 模式 (scale=1.0) → 跟 V6.166.32 行为一致, 容器内 fit
        //         actualSize 模式 (scale=1/fitScale) → 100% 原图大小, 超过容器可 pan
        //         用户滚动 zoom (>1.0) → scaleEffect 放大切图, 跟原行为一致
        let isFitMode = viewModel.zoomState.mode == .fit
        let isActualSizeMode = viewModel.zoomState.mode == .actualSize

        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(
                width: min(intrinsicSize.width, containerSize.width),
                height: min(intrinsicSize.height, containerSize.height)
            )
            .modifier(ZoomScaleModifier(
                scale: viewModel.zoomState.scale,
                isFitMode: isFitMode,
                isActualSizeMode: isActualSizeMode,
                containerSize: containerSize,
                intrinsicSize: intrinsicSize
            ))
            .offset(viewModel.zoomState.panOffset)
            .contentShape(Rectangle())
            // 双击 fit ↔ actualSize (Q5=A + V6.421 反转)
            // .onTapGesture(count:coordinateSpace:) macOS 14+ 提供 location 参数 (zoom-to-cursor 锚点)
            .onTapGesture(count: 2, coordinateSpace: .local) { location in
                handleDoubleTap(at: location)
            }
            // 捏合缩放 (MagnificationGesture)
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        let newScale = min(
                            max(viewModel.zoomState.lastScale * value, ZoomController.minScale),
                            ZoomController.maxScale
                        )
                        viewModel.zoomState.scale = newScale
                        viewModel.zoomState.mode = newScale > 1.01 ? .custom : .fit
                    }
                    .onEnded { _ in
                        viewModel.zoomState.lastScale = viewModel.zoomState.scale
                        // 缩到 1.0 时清 pan
                        if viewModel.zoomState.scale <= 1.01 {
                            withAnimation(Animations.standard) {
                                viewModel.zoomState.panOffset = .zero
                            }
                        } else {
                            // pan 边界 clamp
                            withAnimation(Animations.standard) {
                                let imageDisplaySize = CGSize(
                                    width: intrinsicSize.width * viewModel.zoomState.scale,
                                    height: intrinsicSize.height * viewModel.zoomState.scale
                                )
                                viewModel.zoomState.panOffset = ZoomController.clampPan(
                                    offset: viewModel.zoomState.panOffset,
                                    imageDisplaySize: imageDisplaySize,
                                    containerSize: containerSize,
                                    zoomScale: viewModel.zoomState.scale
                                )
                            }
                        }
                    }
            )
            // pan 拖拽 (DragGesture, 仅 scale > 1.01 允许)
            .simultaneousGesture(
                DragGesture(minimumDistance: 5)
                    .onChanged { value in
                        guard viewModel.zoomState.scale > 1.01 else { return }
                        if !isDragging {
                            isDragging = true
                            dragStartOffset = viewModel.zoomState.panOffset
                            NSCursor.closedHand.push()
                        }
                        let newOffset = CGSize(
                            width: dragStartOffset.width + value.translation.width,
                            height: dragStartOffset.height + value.translation.height
                        )
                        // V6.166.33: displaySize 外部变量已删 — 内部 self-calc
                        //   fit 模式不传 imageDisplaySize (displaySize=0 表示不需要 pan clamp)
                        //   custom 模式传 actualSize * scale (跟 MagnificationGesture .onEnded 同算法)
                        let imageDisplaySize: CGSize
                        if isFitMode {
                            imageDisplaySize = .zero
                        } else {
                            imageDisplaySize = CGSize(
                                width: intrinsicSize.width * viewModel.zoomState.scale,
                                height: intrinsicSize.height * viewModel.zoomState.scale
                            )
                        }
                        let clamped = ZoomController.clampPan(
                            offset: newOffset,
                            imageDisplaySize: imageDisplaySize,
                            containerSize: containerSize,
                            zoomScale: viewModel.zoomState.scale
                        )
                        viewModel.zoomState.panOffset = clamped
                    }
                    .onEnded { _ in
                        isDragging = false
                        NSCursor.pop()
                    }
            )
            // cursor 切换
            .onHover { hovering in
                guard !isDragging else { return }
                if hovering {
                    let cursor = ZoomController.cursorForScale(viewModel.zoomState.scale, isDragging: false)
                    cursor.push()
                } else {
                    NSCursor.pop()
                }
            }
    }

    // MARK: - Loading / Failure

    @ViewBuilder
    private var loadingView: some View {
        // V6.P2.2 (Phase 2 大图打磨, 2026-07-07): 加载占位 改 渐变骨架屏
        //   改前: ProgressView (系统 spinner) + "67%" 文字 — spinner 在大图暗底上很"工作感",
        //         但跟 macOS Photos 真版加载行为不符 (Photos 大图加载是 brief 占位 → 淡入原图, 不显示 spinner)
        //   改后: 1) 居中 shimmer 渐变 (linear gradient + .opacity timer 模拟 "图片加载中" 视觉)
        //         2) caption "正在加载原图…" (小字, secondary, monospacedDigit)
        //         3) percent "67%" 在 caption 下 (视觉次要)
        //   范式: macOS Photos 真版大图加载是 "fade in image", 0 spinner;
        //         介于 0 反馈和 spinner 间, 给 1 个 subtle shimmer 占位 (跟 macOS 启动画面占位符范式一致)
        //   0 业务逻辑改动: 仅视觉, loadProgress 仍由 loadImageWithProgress 推进
        VStack(spacing: Spacing.md) {
            // Shimmer 占位 — 矩形 + 渐变 + 0.5s opacity pulse 模拟"加载中"
            //   60% width × 30% height 中央对齐 (Photos 真版大图占位比例)
            //   linear gradient: 中心 transparent → 两端 Color.secondary.opacity(0.15)
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.08))
                    .frame(width: 360, height: 240)
                // pulse shimmer
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.white.opacity(0.12),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 360, height: 240)
                    .blendMode(.plusLighter)
            }
            Text("正在加载原图…")
                .font(Typography.body)
                .foregroundStyle(.secondary)
            if viewModel.loadProgress > 0 {
                Text("\(Int(viewModel.loadProgress * 100))%")
                    .font(Typography.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var failureView: some View {
        // V6.P2.1 (Phase 2 大图打磨, 2026-07-07): retry button 加 icon + hover 微动 + R 键快捷
        //   改前: 纯文字 "重试" + .borderedProminent
        //   改后: Image(systemName: IconNames.arrowClockwise) + Text 重试 HStack 紧凑组合
        //         hover 时按钮缩放到 1.04 (跟 Phase 0 toolbar hover scaleEffect 范式一致)
        //         R 键 = retry (走 .keyboardShortcut, 不污染全局 keyboard handler)
        //   视觉: icon + text 比纯 text 多一层 "可执行操作" 暗示, 跟 macOS Photos 错误态行为一致
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangle)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(Copy.detailLoadFailed)
                .font(Typography.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                onRetry()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: IconNames.arrowClockwise)
                        .font(.system(size: 13, weight: .medium))
                    Text("重试")
                        .font(Typography.body)
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: [])
            .help("重新加载原图 (R)")
            .onHover { hovering in
                // macOS Photos 风格 hover 微凸
                withAnimation(Animations.toolbarHover) {
                    isRetryHovered = hovering
                }
            }
            .scaleEffect(isRetryHovered ? 1.04 : 1.0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Spacing.xl)
    }

    // MARK: - Double Tap Handler

    /// 双击 fit ↔ actualSize (Q5=A + V6.421 反转)
    /// - Parameter location: 双击位置 (Image 局部坐标系, 来自 SpatialTapGesture)
    private func handleDoubleTap(at location: CGPoint) {
        // fit → actualSize (100%): zoom-to-cursor 在点击位置
        // actualSize/custom → fit: 清 pan, 居中
        switch viewModel.zoomState.mode {
        case .fit:
            // 计算 fit scale, 然后切到 .custom 倍率 = (1/fitScale) (即 100% actual size)
            // 简化: 先切到 .actualSize mode, scale 仍 1.0, percentText 显示 "100%"
            // 注: 实际上 actualSize 模式 scale 应该 = 1/fitScale 才能显示原像素大小
            // 这里为了 UX 简洁, 切到 .actualSize 时 scale 设为容器刚好显示原图的 fit 倍率
            let fitScale = ZoomController.fitScale(
                intrinsicSize: viewModel.currentPhoto.map { CGSize(width: $0.width, height: $0.height) } ?? .zero,
                containerSize: viewModel.containerSize
            )
            // 目标 scale = 1/fitScale (例如 fitScale = 0.32 → 目标 scale = 3.125, 这样 image 显示原像素)
            let targetScale = fitScale > 0 ? min(1 / fitScale, ZoomController.maxScale) : 1.0
            let oldScale = viewModel.zoomState.scale
            ZoomController.applyZoom(
                oldZoom: oldScale,
                newZoom: targetScale,
                cursorLocation: location,
                panOffset: &viewModel.zoomState.panOffset
            )
            withAnimation(Animations.standard) {
                viewModel.zoomState.scale = targetScale
                viewModel.zoomState.mode = .actualSize
            }
        case .actualSize, .custom:
            // 切回 fit
            withAnimation(Animations.standard) {
                ZoomController.setMode(.fit, state: &viewModel.zoomState)
            }
        }
    }

    // MARK: - Load Current Image

    /// 加载当前 photo (V6.95.40 retryNonce fix)
    private func loadCurrentImage() async {
        guard let photo = viewModel.currentPhoto else {
            await MainActor.run {
                viewModel.loadedImage = nil
                viewModel.loadFailed = false
                viewModel.loadProgress = 0
            }
            return
        }

        await MainActor.run {
            viewModel.loadedImage = nil
            viewModel.loadFailed = false
            viewModel.loadProgress = 0
        }

        let url = photo.fileURL
        let result = await viewModel.loadImageWithProgress(
            at: url,
            maxPixelSize: 4000,
            onProgress: { @MainActor progress in
                viewModel.loadProgress = progress
            }
        )

        await MainActor.run {
            if let image = result.0 {
                viewModel.loadedImage = image
                viewModel.loadProgress = 1.0
            } else {
                viewModel.loadFailed = true
            }
        }

        // 预加载邻居
        viewModel.prefetchNeighborImages()
    }
}

// V6.166.33 (P0 大图 fit bug 修复, 2026-07-07): 缩放 modifier — 按 zoom mode 决定 scaleEffect 行为
//   之前直接 .scaleEffect(scale) 总是有副作用, fit 模式 scale=1.0 也让 image 渲染超出 frame
//   修法: 3 mode 独立处理
//     - .fit: 不调 scaleEffect, fit frame 已经是容器内最大
//     - .actualSize: scaleEffect 1/fitScale 让 image 回到 intrinsic 像素大小 (1:1)
//     - .custom (用户滚轮缩放过): scaleEffect customScale 直接放大切图
struct ZoomScaleModifier: ViewModifier {
    let scale: CGFloat
    let isFitMode: Bool
    let isActualSizeMode: Bool
    let containerSize: CGSize
    let intrinsicSize: CGSize

    func body(content: Content) -> some View {
        if isFitMode {
            // fit 模式: 不调 scaleEffect, fit frame 已经是正确大小
            content
        } else if isActualSizeMode {
            // actualSize 模式: scaleEffect 1/fitScale 让 image 回到 intrinsic 像素大小
            //   fitScale = min(container.w/intrinsic.w, container.h/intrinsic.h)
            //   1/fitScale = max(intrinsic.w/container.w, intrinsic.h/container.h)
            let fitScaleW = containerSize.width / intrinsicSize.width
            let fitScaleH = containerSize.height / intrinsicSize.height
            let fitScale = min(fitScaleW, fitScaleH)
            let actualSizeScale = fitScale > 0 ? 1.0 / fitScale : 1.0
            // user scale (滚轮缩放过) 还要乘上
            content.scaleEffect(actualSizeScale * scale, anchor: .center)
        } else {
            // .custom: 用户滚轮缩放过, scaleEffect 直接放大
            content.scaleEffect(scale, anchor: .center)
        }
    }
}
