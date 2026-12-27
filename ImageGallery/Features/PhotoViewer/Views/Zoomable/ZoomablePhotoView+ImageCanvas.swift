import AppKit
import SwiftUI

extension ZoomablePhotoView {
    // MARK: - Photo Image

    @ViewBuilder
    func photoImageView(image: NSImage, containerSize: CGSize) -> some View {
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
                        // Magnification is cumulative. Reuse the original pan and anchor
                        // so intermediate events never compound the previous offset.
                        if pinchStart == nil {
                            pinchStart = (displayScale, viewModel.zoomState.panOffset, latestPointerLocation)
                        }
                        guard let start = pinchStart else { return }
                        let newScale = min(
                            max((start.scale) * value, ZoomController.minScale),
                            ZoomController.maxScale
                        )
                        let displayedSize = ZoomController.displayedImageSize(
                            intrinsicSize: intrinsicSize,
                            containerSize: containerSize,
                            displayScale: newScale
                        )
                        if let pointer = start.pointer {
                            viewModel.zoomState.panOffset = ZoomController.anchoredPanOffset(
                                oldZoom: start.scale,
                                newZoom: newScale,
                                localLocation: pointer,
                                localSize: imageLayoutSize,
                                currentPanOffset: start.pan,
                                imageDisplaySize: displayedSize,
                                containerSize: containerSize
                            )
                        }
                        viewModel.zoomState.scale = newScale
                        viewModel.zoomState.mode = newScale > 1.01 ? .custom : .fit
                    }
                    .onEnded { _ in
                        pinchStart = nil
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
}

