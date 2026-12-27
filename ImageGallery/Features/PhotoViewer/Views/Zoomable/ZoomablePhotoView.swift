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
///   1. Surface.contentCanvas 背景
///   2. 大图 (if loadedImage != nil) + 手势
///   3. 加载占位 (if loadedImage == nil && !loadFailed) — spinner + progress
///   4. 失败 retry (if loadFailed)
struct ZoomablePhotoView: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onRetry: () -> Void

    /// 是否正在 pan (跟 DragGesture 同步)
    @State var isDragging = false
    /// 拖拽起点 (用于 .offset 增量)
    @State var dragStartOffset: CGSize = .zero
    /// The effective fitted-image scale captured at the beginning of a pinch.
    @State var pinchStart: (scale: CGFloat, pan: CGSize, pointer: CGPoint?)?
    /// SwiftUI's magnification callback has no location on macOS. Keep the
    /// latest pointer position so a trackpad pinch preserves the point under
    /// the pointer instead of always expanding from the image centre.
    @State var latestPointerLocation: CGPoint?
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    /// 共享元素转场状态。没有宿主时（例如预览或其他入口）保持 nil，
    /// 转场整体不参与，不影响查看器本身的显示。
    @Environment(PhotoViewerTransitionState.self) var sharedTransition: PhotoViewerTransitionState?

    func publishTransitionDestination(_ rect: CGRect, image: NSImage) {
        guard let photoID = viewModel.currentPhotoID else { return }
        // 只交最终图。缓存预览（installCachedPreview 装上的网格图）不交：
        // 飞行途中覆盖层退回用缩略图占位（糊但不闪），等最终图就绪再交接，
        // 覆盖层和查看器在同一时刻都是最终图，交叉淡化才无缝。
        sharedTransition?.publishDestination(rect, image: viewModel.hasFinalPreview ? image : nil, photoID: photoID)
    }

    /// 发布终点矩形，**不依赖图片解码**。用 `Photo` 持久化的像素尺寸 + 容器
    /// 尺寸即可算出 fit 后的画面矩形，查看器一挂载就发布——覆盖层不必等解码
    /// 完成才能飞向大图位置。位图（`loadedImage`）此刻可能还是 nil，解码完成
    /// 后由 `photoImageView` 里的发布补上。
    func publishDestinationRect(containerSize: CGSize, frameInGlobal: CGRect) {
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
        sharedTransition?.publishDestination(pictureRect, image: viewModel.hasFinalPreview ? viewModel.loadedImage : nil, photoID: photo.id)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Surface.contentCanvas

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
                    if let photo = viewModel.currentPhoto {
                        DeferredPreviewIndicator {
                            loadingView(containerSize: proxy.size)
                        }
                        .id(PhotoDetailViewModel.RenderedImageKey(photoID: photo.id, sourceURL: photo.fileURL))
                        .transition(.identity)
                    }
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
                        .onChange(of: viewModel.hasFinalPreview) { _, ready in
                            guard ready else { return }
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
            .onChange(of: viewModel.currentPhotoID) { _, _ in
                pinchStart = nil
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
}

/// Applies one stable transform to the fitted image across every zoom mode.
struct ZoomScaleModifier: ViewModifier {
    let scale: CGFloat
    func body(content: Content) -> some View {
        content.scaleEffect(scale, anchor: .center)
    }
}
