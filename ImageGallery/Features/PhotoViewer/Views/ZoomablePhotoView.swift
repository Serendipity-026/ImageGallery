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
    /// The effective fitted-image scale captured at the beginning of a pinch.
    @State private var magnificationStartScale: CGFloat?
    /// Retry button hover state.
    @State private var isRetryHovered: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        let imageLayoutSize = CGSize(
            width: min(intrinsicSize.width, containerSize.width),
            height: min(intrinsicSize.height, containerSize.height)
        )
        let displayScale = ZoomController.displayScale(
            for: viewModel.zoomState,
            intrinsicSize: intrinsicSize,
            containerSize: containerSize
        )

        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(
                width: imageLayoutSize.width,
                height: imageLayoutSize.height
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
                handleDoubleTap(
                    at: location,
                    imageLayoutSize: imageLayoutSize,
                    intrinsicSize: intrinsicSize,
                    containerSize: containerSize
                )
            }
            // 捏合缩放 (MagnificationGesture)
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        if magnificationStartScale == nil {
                            magnificationStartScale = displayScale
                        }
                        let newScale = min(
                            max((magnificationStartScale ?? displayScale) * value, ZoomController.minScale),
                            ZoomController.maxScale
                        )
                        viewModel.zoomState.scale = newScale
                        viewModel.zoomState.mode = newScale > 1.01 ? .custom : .fit
                    }
                    .onEnded { _ in
                        magnificationStartScale = nil
                        let finalDisplayScale = ZoomController.displayScale(
                            for: viewModel.zoomState,
                            intrinsicSize: intrinsicSize,
                            containerSize: containerSize
                        )
                        viewModel.zoomState.lastScale = finalDisplayScale
                        // 缩到 1.0 时清 pan
                        if finalDisplayScale <= 1.01 {
                            withAnimation(reduceMotion ? nil : Animations.standard) {
                                viewModel.zoomState.panOffset = .zero
                            }
                        } else {
                            // pan 边界 clamp
                            withAnimation(reduceMotion ? nil : Animations.standard) {
                                let imageDisplaySize = ZoomController.displayedImageSize(
                                    intrinsicSize: intrinsicSize,
                                    containerSize: containerSize,
                                    displayScale: finalDisplayScale
                                )
                                viewModel.zoomState.panOffset = ZoomController.clampPan(
                                    offset: viewModel.zoomState.panOffset,
                                    imageDisplaySize: imageDisplaySize,
                                    containerSize: containerSize,
                                    zoomScale: finalDisplayScale
                                )
                            }
                        }
                    }
            )
            // pan 拖拽 (DragGesture, 仅 scale > 1.01 允许)
            .simultaneousGesture(
                DragGesture(minimumDistance: 5)
                    .onChanged { value in
                        guard displayScale > 1.01 else { return }
                        if !isDragging {
                            isDragging = true
                            dragStartOffset = viewModel.zoomState.panOffset
                            NSCursor.closedHand.push()
                        }
                        let newOffset = CGSize(
                            width: dragStartOffset.width + value.translation.width,
                            height: dragStartOffset.height + value.translation.height
                        )
                        let imageDisplaySize = ZoomController.displayedImageSize(
                            intrinsicSize: intrinsicSize,
                            containerSize: containerSize,
                            displayScale: displayScale
                        )
                        let clamped = ZoomController.clampPan(
                            offset: newOffset,
                            imageDisplaySize: imageDisplaySize,
                            containerSize: containerSize,
                            zoomScale: displayScale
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
                    let cursor = ZoomController.cursorForScale(displayScale, isDragging: false)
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
            Text(Copy.viewerPreviewLoading)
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
                    Text(Copy.immersiveRetry)
                        .font(Typography.body)
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: [])
            .help(Copy.viewerPreviewRetryHelp)
            .onHover { hovering in
                // macOS Photos 风格 hover 微凸
                withAnimation(reduceMotion ? nil : Animations.toolbarHover) {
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
    /// - Parameters:
    ///   - location: 双击位置，使用 Image 左上角为原点的局部坐标系。
    ///   - imageLayoutSize: 接收双击的 Image 布局尺寸。
    ///   - intrinsicSize: 当前解码预览尺寸。
    ///   - containerSize: Viewer 内容 viewport 尺寸。
    private func handleDoubleTap(
        at location: CGPoint,
        imageLayoutSize: CGSize,
        intrinsicSize: CGSize,
        containerSize: CGSize
    ) {
        // fit → actualSize (100%): zoom-to-cursor 在点击位置
        // actualSize/custom → fit: 清 pan, 居中
        switch viewModel.zoomState.mode {
        case .fit:
            // The viewer always holds a bounded preview, so this is 1:1 of
            // the decoded preview rather than an implicit request for a camera original.
            let fitScale = ZoomController.fitScale(
                intrinsicSize: intrinsicSize,
                containerSize: containerSize
            )
            // 目标 scale = 1/fitScale (例如 fitScale = 0.32 → 目标 scale = 3.125, 这样 image 显示原像素)
            let targetScale = fitScale > 0 ? 1 / fitScale : 1.0
            let displayedSize = ZoomController.displayedImageSize(
                intrinsicSize: intrinsicSize,
                containerSize: containerSize,
                displayScale: targetScale
            )
            let panOffset = ZoomController.anchoredPanOffset(
                oldZoom: max(viewModel.zoomState.scale, 1.0),
                newZoom: targetScale,
                localLocation: location,
                localSize: imageLayoutSize,
                currentPanOffset: viewModel.zoomState.panOffset,
                imageDisplaySize: displayedSize,
                containerSize: containerSize
            )
            withAnimation(reduceMotion ? nil : Animations.standard) {
                // Actual-size rendering already applies 1 / fitScale. Keep the
                // state scale at 1 to avoid applying that factor twice.
                viewModel.zoomState.panOffset = panOffset
                viewModel.zoomState.scale = 1.0
                viewModel.zoomState.mode = .actualSize
            }
        case .actualSize, .custom:
            // 切回 fit
            withAnimation(reduceMotion ? nil : Animations.standard) {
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
                viewModel.loadedImagePhotoID = nil
                viewModel.loadFailed = false
                viewModel.loadProgress = 0
            }
            return
        }

        let shouldClearImage = viewModel.loadedImagePhotoID != photo.id
        await MainActor.run {
            if shouldClearImage {
                viewModel.loadedImage = nil
                viewModel.loadedImagePhotoID = nil
            }
            viewModel.loadFailed = false
            viewModel.loadProgress = 0
        }

        let url = photo.fileURL
        let result = await viewModel.loadImageWithProgress(
            at: url,
            maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
            onProgress: { @MainActor progress in
                viewModel.loadProgress = progress
            }
        )

        // `.task(id:)` cancels stale work, but a shared decode can still
        // finish after that cancellation. Never publish an image for a photo
        // that is no longer selected.
        guard !Task.isCancelled,
              viewModel.currentPhotoID == photo.id else { return }

        await MainActor.run {
            if let image = result.0 {
                viewModel.loadedImage = image
                viewModel.loadedImagePhotoID = photo.id
                viewModel.loadProgress = 1.0
            } else if viewModel.loadedImage == nil {
                viewModel.loadFailed = true
            }
        }

        // 预加载邻居
        guard !Task.isCancelled, viewModel.currentPhotoID == photo.id else { return }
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
            let actualSizeScale = ZoomController.actualSizeScale(
                intrinsicSize: intrinsicSize,
                containerSize: containerSize
            )
            // user scale (滚轮缩放过) 还要乘上
            content.scaleEffect(actualSizeScale * scale, anchor: .center)
        } else {
            // .custom: 用户滚轮缩放过, scaleEffect 直接放大
            content.scaleEffect(scale, anchor: .center)
        }
    }
}
