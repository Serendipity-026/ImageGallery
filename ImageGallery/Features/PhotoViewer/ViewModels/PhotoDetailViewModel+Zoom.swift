//
//  PhotoDetailViewModel+Zoom.swift
//  ImageGallery
//
//  Viewport reconciliation, zoom actions, and scale feedback.
//


import AppKit
import CoreGraphics
import Foundation

// MARK: - Viewport
extension PhotoDetailViewModel {
    /// Reconciles zoom geometry in the same layout pass as a viewport resize.
    /// Window and split-view resizing are direct manipulation, so this clamps
    /// without an additional animation that would visibly lag behind the pane.
    func updateViewportSize(_ size: CGSize) {
        containerSize = size
        let requestedPreviewPixelSize = PhotoViewerImageRequest.maxPixelSize(for: size)
        previewResizeTask?.cancel()
        previewResizeTask = nil
        if loadedImage == nil {
            // Establish the first request immediately, before any photo is visible.
            viewerPreviewPixelSize = requestedPreviewPixelSize
        } else if requestedPreviewPixelSize > viewerPreviewPixelSize {
            // Preserve the visible rendition while the inspector or window is
            // moving. Only upgrade after the viewport has stopped changing.
            previewResizeTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .milliseconds(250)) }
                catch { return }
                guard let self, !Task.isCancelled else { return }
                self.viewerPreviewPixelSize = requestedPreviewPixelSize
                self.previewResizeTask = nil
            }
        }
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
}

// MARK: - Zoom actions
extension PhotoDetailViewModel {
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

    /// 工具栏滑轨的直接设置入口。连续拖动时不弹百分比浮层，
    /// 避免每 0.05 步都打断一次。
    func setZoomScale(_ scale: CGFloat) {
        let clamped = min(max(scale, ZoomController.minScale), ZoomController.maxScale)
        if clamped <= ZoomController.minScale + 0.01 {
            ZoomController.setMode(.fit, state: &zoomState)
        } else {
            ZoomController.setMode(.custom, state: &zoomState, customScale: clamped)
            zoomState.lastScale = zoomState.scale
        }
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

    /// 工具栏滑轨读取的当前倍率，已夹在 1×–8× 之间。
    var chromeZoomScale: CGFloat {
        min(max(currentDisplayScale, ZoomController.minScale), ZoomController.maxScale)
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
