import SwiftUI

extension ZoomablePhotoView {
    // MARK: - Double Tap Handler

    /// 双击 fit ↔ actualSize.
    /// - Parameters:
    ///   - location: 双击位置，使用 Image 左上角为原点的局部坐标系。
    ///   - imageLayoutSize: 接收双击的 Image 布局尺寸。
    ///   - intrinsicSize: 当前解码预览尺寸。
    ///   - containerSize: Viewer 内容 viewport 尺寸。
    func handleDoubleTap(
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
}

