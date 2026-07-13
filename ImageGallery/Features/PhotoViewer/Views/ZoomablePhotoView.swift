//
//  ZoomablePhotoView.swift
//  ImageGallery
//
//  Single-photo renderer with loading, failure, zoom, pan, and cursor behavior.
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
    /// Retry button hover state.
    @State private var isRetryHovered: Bool = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(NSColor.windowBackgroundColor)

                if let image = viewModel.loadedImage {
                    photoImageView(image: image, containerSize: proxy.size)
                        .id(viewModel.currentPhoto?.id ?? UUID())
                        // Initial entry fades in; user navigation gets directional slide.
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
        // fit 模式不调 scaleEffect (SwiftUI Image + .frame + .scaleEffect 链上 scale=1.0 会让
        // image 渲染超出 .frame 边界). actualSize 模式才调 (1/fitScale → 100% 原图大小)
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
            // 双击 fit ↔ actualSize.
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
                        // Fit mode does not need pan clamp; zoomed modes clamp against displayed image size.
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

    /// 双击 fit ↔ actualSize.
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
            var panOffset = viewModel.zoomState.panOffset
            ZoomController.applyZoom(
                oldZoom: max(viewModel.zoomState.scale, 1.0),
                newZoom: targetScale,
                cursorLocation: location,
                panOffset: &panOffset
            )
            withAnimation(Animations.standard) {
                // Actual-size rendering already applies 1 / fitScale. Keep the
                // state scale at 1 to avoid applying that factor twice.
                viewModel.zoomState.panOffset = panOffset
                viewModel.zoomState.scale = 1.0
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

    /// 加载当前 photo。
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

/// Applies zoom scaling according to fit, actual-size, or custom zoom mode.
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
