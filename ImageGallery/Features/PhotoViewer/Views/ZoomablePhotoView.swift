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
///   1. Surface.viewerCanvas 背景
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
    /// SwiftUI's magnification callback has no location on macOS. Keep the
    /// latest pointer position so a trackpad pinch preserves the point under
    /// the pointer instead of always expanding from the image centre.
    @State private var latestPointerLocation: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 共享元素转场状态。没有宿主时（例如预览或其他入口）保持 nil，
    /// 转场整体不参与，不影响查看器本身的显示。
    @Environment(PhotoViewerTransitionState.self) private var sharedTransition: PhotoViewerTransitionState?

    /// 最终图（viewer 尺寸的解码结果）是否就绪。
    ///
    /// `installCachedPreview` 会先装一张网格缓存图进 `loadedImage`
    /// （`loadProgress` 仅 0.15），随后 `loadImageWithProgress` 解码完成才把
    /// 最终图赋给 `loadedImage` 并把 `loadProgress` 顶到 1.0。只有后者才能
    /// 拿来和查看器交叉淡化交接——否则交接那一刻覆盖层和查看器都还是低分辨率
    /// 缓存图，最终图随后瞬时替换上来，那次糊→清就是用户看到的「闪」。
    private var hasFinalImage: Bool {
        viewModel.loadProgress >= 1.0
    }

    private func publishTransitionDestination(_ rect: CGRect, image: NSImage) {
        guard let photoID = viewModel.currentPhotoID else { return }
        // 只交最终图。缓存预览（installCachedPreview 装上的网格图）不交：
        // 飞行途中覆盖层退回用缩略图占位（糊但不闪），等最终图就绪再交接，
        // 覆盖层和查看器在同一时刻都是最终图，交叉淡化才无缝。
        sharedTransition?.publishDestination(rect, image: hasFinalImage ? image : nil, photoID: photoID)
    }

    /// 发布终点矩形，**不依赖图片解码**。用 `Photo` 持久化的像素尺寸 + 容器
    /// 尺寸即可算出 fit 后的画面矩形，查看器一挂载就发布——覆盖层不必等解码
    /// 完成才能飞向大图位置。位图（`loadedImage`）此刻可能还是 nil，解码完成
    /// 后由 `photoImageView` 里的发布补上。
    private func publishDestinationRect(containerSize: CGSize, frameInGlobal: CGRect) {
        guard let photo = viewModel.currentPhoto else { return }
        let intrinsic = CGSize(width: CGFloat(photo.width), height: CGFloat(photo.height))
        guard intrinsic.width > 0, intrinsic.height > 0 else { return }
        // 与 photoImageView 一致的 fit 逻辑：frame 尺寸 = min(原图, 容器)。
        let imageLayoutSize = CGSize(
            width: min(intrinsic.width, containerSize.width),
            height: min(intrinsic.height, containerSize.height)
        )
        let displayed = ZoomController.displayedImageSize(
            intrinsicSize: intrinsic,
            containerSize: imageLayoutSize,
            displayScale: 1
        )
        let pictureRect = CGRect(
            x: frameInGlobal.midX - displayed.width / 2,
            y: frameInGlobal.midY - displayed.height / 2,
            width: displayed.width,
            height: displayed.height
        )
        sharedTransition?.publishDestination(pictureRect, image: hasFinalImage ? viewModel.loadedImage : nil, photoID: photo.id)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Surface.viewerCanvas

                if let image = viewModel.loadedImage {
                    photoImageView(image: image, containerSize: proxy.size)
                        // Identity follows the rendered bitmap, not the target
                        // selection. A new selection clears its prior bitmap
                        // before loading so visible pixels never disagree with
                        // the title and actions for the selected photo.
                        .id(viewModel.loadedImageRenderKey)
                        .transition(photoTransition)
                } else if viewModel.loadFailed {
                    failureView
                } else {
                    loadingView(containerSize: proxy.size)
                }
            }
            .contentShape(Rectangle())  // 让空白区也接收手势
            .clipped()
            // 终点矩形：查看器一挂载就发布，不依赖图片解码，让覆盖层能立刻
            // 飞向大图位置（而不是等解码完成才飞，导致几秒后跳一下）。
            .background {
                GeometryReader { containerProxy in
                    let frameInGlobal = containerProxy.frame(in: .global)
                    Color.clear
                        .onAppear {
                            publishDestinationRect(
                                containerSize: containerProxy.size,
                                frameInGlobal: frameInGlobal
                            )
                        }
                        .onChange(of: frameInGlobal) { _, newFrame in
                            publishDestinationRect(
                                containerSize: newFrame.size,
                                frameInGlobal: newFrame
                            )
                        }
                        // 最终图就绪时，即使容器 frame 没变也要重新发布位图——
                        // 否则覆盖层拿不到最终图，交接时仍用缩略图，查看器随后
                        // 把缓存图换成最终图那一下就是「闪」。
                        .onChange(of: viewModel.loadProgress) { _, progress in
                            guard progress >= 1.0 else { return }
                            publishDestinationRect(
                                containerSize: containerProxy.size,
                                frameInGlobal: frameInGlobal
                            )
                        }
                }
            }
            .onAppear {
                viewModel.imageGlobalFrame = proxy.frame(in: .global)
                viewModel.updateViewportSize(proxy.size)
            }
            .onChange(of: proxy.size) { _, newSize in
                viewModel.imageGlobalFrame = proxy.frame(in: .global)
                viewModel.updateViewportSize(newSize)
            }
            .task(id: PhotoDetailViewModel.LoadTaskKey(
                photoID: viewModel.currentPhotoID,
                sourceURL: viewModel.currentPhoto?.fileURL,
                retryNonce: viewModel.retryNonce,
                previewPixelSize: Int(viewModel.viewerPreviewPixelSize.rounded())
            )) {
                await loadCurrentImage()
            }
            .onDisappear {
                viewModel.cancelViewerImageRequests()
            }
        }
    }

    // MARK: - Photo Image

    @ViewBuilder
    private func photoImageView(image: NSImage, containerSize: CGSize) -> some View {
        let intrinsicSize = image.size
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
            // 共享元素转场的终点：这个 Image 落位后的**画面**矩形。
            //
            // 不能直接拿 `.frame` 的矩形：外框是
            // `min(width, container)` × `min(height, container)`，并不保持
            // 原图比例，而 `.aspectRatio(.fit)` 会在里面再缩一次并居中。
            // 超宽、超高或非标准比例的照片，外框比画面大一圈，图会飞到一个
            // 偏大的矩形里，落地时再缩一下。这里按 fit 后的真实尺寸居中取。
            .background {
                GeometryReader { imageProxy in
                    let frameRect = imageProxy.frame(in: .global)
                    let displayed = ZoomController.displayedImageSize(
                        intrinsicSize: intrinsicSize,
                        containerSize: imageLayoutSize,
                        displayScale: 1
                    )
                    let pictureRect = CGRect(
                        x: frameRect.midX - displayed.width / 2,
                        y: frameRect.midY - displayed.height / 2,
                        width: displayed.width,
                        height: displayed.height
                    )
                    Color.clear
                        .onAppear {
                            publishTransitionDestination(pictureRect, image: image)
                        }
                        .onChange(of: pictureRect) { _, rect in
                            publishTransitionDestination(rect, image: image)
                        }
                }
            }
            .modifier(ZoomScaleModifier(
                scale: ZoomController.renderScale(
                    for: viewModel.zoomState,
                    intrinsicSize: intrinsicSize,
                    containerSize: containerSize
                ),
            ))
            .offset(viewModel.zoomState.panOffset)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case let .active(location) = phase {
                    latestPointerLocation = location
                }
            }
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
                        let displayedSize = ZoomController.displayedImageSize(
                            intrinsicSize: intrinsicSize,
                            containerSize: containerSize,
                            displayScale: newScale
                        )
                        if let latestPointerLocation {
                            viewModel.zoomState.panOffset = ZoomController.anchoredPanOffset(
                                oldZoom: magnificationStartScale ?? displayScale,
                                newZoom: newScale,
                                localLocation: latestPointerLocation,
                                localSize: imageLayoutSize,
                                currentPanOffset: viewModel.zoomState.panOffset,
                                imageDisplaySize: displayedSize,
                                containerSize: containerSize
                            )
                        }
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
                            withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
                                viewModel.zoomState.panOffset = .zero
                            }
                        } else {
                            // pan 边界 clamp
                            withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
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
    private func loadingView(containerSize: CGSize) -> some View {
        // The Viewer can temporarily become a narrow canvas while its
        // inspector changes presentation. Keep the loading placeholder inside
        // that canvas instead of clipping a fixed 360 × 240 rectangle at the
        // sides during the transition.
        let horizontalMargin = Spacing.xxl * 2
        let verticalMargin = Spacing.xxl * 2
        let previewWidth = min(360, max(0, containerSize.width - horizontalMargin))
        let previewHeight = min(
            min(240, max(0, containerSize.height - verticalMargin)),
            previewWidth * 2 / 3
        )
        let normalizedProgress = min(max(viewModel.loadProgress, 0), 1)
        VStack(spacing: Spacing.md) {
            RoundedRectangle(cornerRadius: Radius.md)
                .fill(Color.secondary.opacity(0.08))
                .frame(width: previewWidth, height: previewHeight)
                .overlay {
                    if normalizedProgress > 0 {
                        ProgressView(value: normalizedProgress)
                            .progressViewStyle(.linear)
                            .frame(width: min(180, previewWidth * 0.6))
                            .accessibilityLabel(Copy.viewerPreviewLoading)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(Copy.viewerPreviewLoading)
                    }
                }
            Text(Copy.viewerPreviewLoading)
                .font(Typography.body)
                .foregroundStyle(.secondary)
            if normalizedProgress > 0 {
                Text(normalizedProgress, format: .percent.precision(.fractionLength(0)))
                    .font(Typography.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                    // Loading progress can update frequently. Under Reduce
                    // Motion, update the value directly instead of making
                    // every percentage tick roll through the text glyphs.
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var failureView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangle)
                .font(Typography.heroBackdropIcon)
                .foregroundStyle(.secondary)
            Text(Copy.detailLoadFailed)
                .font(Typography.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                onRetry()
            } label: {
                HStack(spacing: Spacing.xsPlus) {
                    Image(systemName: IconNames.arrowClockwise)
                        .font(.system(size: 13, weight: .medium))
                    Text(Copy.immersiveRetry)
                        .font(Typography.body)
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: [])
            .help(Copy.viewerPreviewRetryHelp)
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
            withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
                // Actual-size rendering already applies 1 / fitScale. Keep the
                // state scale at 1 to avoid applying that factor twice.
                viewModel.zoomState.panOffset = panOffset
                viewModel.zoomState.scale = 1.0
                viewModel.zoomState.mode = .actualSize
            }
        case .actualSize, .custom:
            // 切回 fit
            withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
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
    private var photoTransition: AnyTransition {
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

    private func horizontalOffset(for edge: Edge) -> CGFloat {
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

/// Applies one stable transform to the fitted image across every zoom mode.
struct ZoomScaleModifier: ViewModifier {
    let scale: CGFloat

    func body(content: Content) -> some View {
        content.scaleEffect(scale, anchor: .center)
    }
}
