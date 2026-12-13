//
//  ZoomController.swift
//  ImageGallery
//
//  Zoom and pan algorithms for large-photo viewing.
//
//  算法细节:
//    - applyZoom (zoom-to-cursor) — 缩放时同步调整 panOffset, 让 cursorLocation 屏幕位置不变
//      公式:
//        anchorInImage = (cursorLocation - oldPan) / oldZoom
//        newPan = cursorLocation - anchorInImage * newZoom
//               = oldPan + (cursorLocation - oldPan) * (1 - newZoom / oldZoom)
//    - clampPan — 缩放 > 1x 时, panOffset.x/y 限制在 [-maxX, +maxX] / [-maxY, +maxY]
//    - cursorForScale — scale > 1.01 时 openHand / closedHand 切换
//    - fitScale — min(containerWidth/intrinsicWidth, containerHeight/intrinsicHeight)
//
//  Chrome hit testing happens at the event-monitor caller; this type only owns math.
//

import AppKit
import CoreGraphics
import Foundation
import SwiftUI

/// Stateless namespace for zoom and pan calculations.
enum ZoomController {
    /// 缩放下限 (1.0 = fit)
    static let minScale: CGFloat = 1.0
    /// 缩放上限 (8x)
    static let maxScale: CGFloat = 8.0

    /// Returns the scale applied to the fitted image. `ZoomState.actualSize`
    /// stores a semantic mode rather than a physical multiplier, so its
    /// effective scale is derived from the current viewport.
    static func displayScale(
        for state: ZoomState,
        intrinsicSize: CGSize,
        containerSize: CGSize
    ) -> CGFloat {
        switch state.mode {
        case .fit:
            return minScale
        case .actualSize:
            return actualSizeScale(intrinsicSize: intrinsicSize, containerSize: containerSize)
        case .custom:
            return state.scale
        }
    }

    /// The single transform applied to the already-fitted image. Keeping fit
    /// at 1 instead of switching modifiers at the first user zoom prevents
    /// SwiftUI from reconciling two unrelated render trees mid-animation.
    static func renderScale(
        for state: ZoomState,
        intrinsicSize: CGSize,
        containerSize: CGSize
    ) -> CGFloat {
        displayScale(
            for: state,
            intrinsicSize: intrinsicSize,
            containerSize: containerSize
        )
    }

    /// Multiplier from the fitted image to one source pixel per display point.
    static func actualSizeScale(intrinsicSize: CGSize, containerSize: CGSize) -> CGFloat {
        let scale = fitScale(intrinsicSize: intrinsicSize, containerSize: containerSize)
        // Actual Size is a semantic promise, not a normal user-zoom step.
        // Do not apply the 8× custom-zoom limit here: a 20,000 px photo in a
        // small window still needs a multiplier above 8 to display one source
        // pixel per screen point.
        return scale > 0 ? 1 / scale : minScale
    }

    /// The rendered image size after fit layout and the current zoom mode.
    static func displayedImageSize(
        intrinsicSize: CGSize,
        containerSize: CGSize,
        displayScale: CGFloat
    ) -> CGSize {
        let fittedScale = fitScale(intrinsicSize: intrinsicSize, containerSize: containerSize)
        return CGSize(
            width: intrinsicSize.width * fittedScale * displayScale,
            height: intrinsicSize.height * fittedScale * displayScale
        )
    }

    /// 缩放 + zoom-to-cursor 同步 pan
    /// - Parameters:
    ///   - oldZoom: 旧缩放倍率 (调前)
    ///   - newZoom: 新缩放倍率 (调后, 已 clamp 到 [minScale, maxScale])
    ///   - cursorLocation: 鼠标在 Image 局部坐标系 (跟 panOffset 同坐标系)
    ///     - nil → 不调整 pan (键盘 +/- 按钮 / 程序化缩放)
    ///     - 非 nil → zoom-to-cursor (滚轮 / 捏合手势)
    ///   - panOffset: inout — 同步调整
    ///   - animated: 是否 withAnimation 包 (默认 true)
    /// - Note: caller 负责把 minScale/maxScale clamp 应用到 newZoom
    static func applyZoom(
        oldZoom: CGFloat,
        newZoom: CGFloat,
        cursorLocation: CGPoint? = nil,
        panOffset: inout CGSize
    ) {
        var newPanOffset = panOffset
        if let cursor = cursorLocation, oldZoom > 0.001 {
            let scaleRatio = newZoom / oldZoom
            let deltaW = (cursor.x - newPanOffset.width) * (1 - scaleRatio)
            let deltaH = (cursor.y - newPanOffset.height) * (1 - scaleRatio)
            newPanOffset = CGSize(
                width: newPanOffset.width + deltaW,
                height: newPanOffset.height + deltaH
            )
        }
        // 缩回 fit 时清 pan, 居中回到 fit
        if newZoom <= 1.01 {
            newPanOffset = .zero
        }
        panOffset = newPanOffset
    }

    /// Converts a top-left-origin local gesture location into the centered
    /// coordinate space used by SwiftUI `offset` and the zoom/pan equations.
    static func centeredZoomLocation(_ location: CGPoint, in localSize: CGSize) -> CGPoint {
        CGPoint(
            x: location.x - localSize.width / 2,
            y: location.y - localSize.height / 2
        )
    }

    /// Produces the bounded pan for a point-anchored zoom. Gesture locations
    /// arrive in the target view's top-left coordinate space, while pan state
    /// is measured from the centered fitted image.
    static func anchoredPanOffset(
        oldZoom: CGFloat,
        newZoom: CGFloat,
        localLocation: CGPoint,
        localSize: CGSize,
        currentPanOffset: CGSize,
        imageDisplaySize: CGSize,
        containerSize: CGSize
    ) -> CGSize {
        let centeredLocation = centeredZoomLocation(localLocation, in: localSize)
        var result = currentPanOffset
        applyZoom(
            oldZoom: oldZoom,
            newZoom: newZoom,
            cursorLocation: centeredLocation,
            panOffset: &result
        )
        return clampPan(
            offset: result,
            imageDisplaySize: imageDisplaySize,
            containerSize: containerSize,
            zoomScale: newZoom
        )
    }

    /// 切到指定模式 — 调整 ZoomState.mode + scale + panOffset
    /// - Parameters:
    ///   - mode: 目标模式 (.fit / .actualSize / .custom)
    ///   - state: inout ZoomState
    ///   - customScale: 当 mode = .custom 时, 用这个 scale (其他模式忽略)
    static func setMode(
        _ mode: ZoomState.Mode,
        state: inout ZoomState,
        customScale: CGFloat = 1.0
    ) {
        switch mode {
        case .fit:
            state.resetToFit()
        case .actualSize:
            state.resetToActualSize()
        case .custom:
            state.mode = .custom
            state.scale = min(max(customScale, minScale), maxScale)
            // pan 不清 — custom 模式可能从 zoomed 状态过渡过来, 保留当前 pan
        @unknown default:
            break
        }
    }

    /// Z 键 fit ↔ actualSize 切换 — toggle 行为
    static func toggleFitActualSize(state: inout ZoomState) {
        switch state.mode {
        case .fit:
            setMode(.actualSize, state: &state)
        case .actualSize, .custom:
            setMode(.fit, state: &state)
        }
    }

    /// Pan 边界 clamp — 缩放 > 1x 时限制 panOffset
    /// - Parameters:
    ///   - offset: 当前 panOffset
    ///   - imageDisplaySize: 大图渲染后尺寸 (intrinsicSize × zoomScale)
    ///   - containerSize: viewport 尺寸 (GeometryReader proxy.size)
    ///   - zoomScale: 当前缩放倍率
    /// - Returns: clamp 后的 CGSize
    /// - Note: 当 imageDisplaySize <= containerSize 时, 对应方向 clamp 到 0 (居中)
    static func clampPan(
        offset: CGSize,
        imageDisplaySize: CGSize,
        containerSize: CGSize,
        zoomScale: CGFloat
    ) -> CGSize {
        // Fit and near-fit states must stay centered.
        guard zoomScale > 1.01 else { return .zero }
        let maxX = max(0, (imageDisplaySize.width - containerSize.width) / 2)
        let maxY = max(0, (imageDisplaySize.height - containerSize.height) / 2)
        let clampedW = min(max(offset.width, -maxX), maxX)
        let clampedH = min(max(offset.height, -maxY), maxY)
        return CGSize(width: clampedW, height: clampedH)
    }

    /// 切下一张图时调用 — 保留 mode, 但清 pan
    /// - Note: caller 决定是否保留 scale (fit 模式重置 1.0, actualSize 保留 1.0, custom 保留 scale)
    static func resetForNewPhoto(state: inout ZoomState, containerSize: CGSize, imageDisplaySize: CGSize) {
        // 清 pan
        state.panOffset = .zero
        state.lastScale = state.scale
        // fit 模式 scale 保持 1.0 (不变), custom 模式保留当前 scale
        // 如果想强制 fit: caller 显式 resetToFit()
    }

    /// 拖拽 cursor 切换 — scale > 1.01 时 openHand / closedHand
    /// - Parameters:
    ///   - scale: 当前缩放倍率
    ///   - isDragging: 是否正在拖拽
    /// - Returns: NSCursor 实例
    static func cursorForScale(_ scale: CGFloat, isDragging: Bool) -> NSCursor {
        if scale <= 1.01 { return .arrow }
        return isDragging ? .closedHand : .openHand
    }

    /// 计算 fit scale — image intrinsic size 在 container 中完整显示的最小缩放比
    /// - Parameters:
    ///   - intrinsicSize: 原图尺寸 (px)
    ///   - containerSize: viewport 尺寸
    /// - Returns: fit scale (e.g. 0.32 表示图缩到 32% 才完整显示)
    static func fitScale(intrinsicSize: CGSize, containerSize: CGSize) -> CGFloat {
        guard intrinsicSize.width > 0, intrinsicSize.height > 0,
              containerSize.width > 0, containerSize.height > 0 else {
            return 1.0
        }
        let scaleX = containerSize.width / intrinsicSize.width
        let scaleY = containerSize.height / intrinsicSize.height
        return min(scaleX, scaleY)
    }

    /// 滚轮 hit test — 是否在 image 区 (排除 chrome / inspector 区域)
    /// - Parameters:
    ///   - locationInWindow: NSEvent.locationInWindow
    ///   - windowSize: NSWindow.frame.size
    ///   - chromeReserved: chrome 区域高度 (top + bottom, 各 50pt)
    ///   - inspectorReserved: 内嵌 inspector 的右侧预留宽度（独立检查器为 0）
    /// - Returns: 是否在 image 区 (true = 滚轮缩放, false = 不响应)
    static func isInImageArea(
        locationInWindow: CGPoint,
        windowSize: CGSize,
        chromeReserved: CGFloat = 100,
        inspectorReserved: CGFloat = 0
    ) -> Bool {
        let inVertical = locationInWindow.y > chromeReserved / 2
                       && locationInWindow.y < windowSize.height - chromeReserved / 2
        let inHorizontal = locationInWindow.x < windowSize.width - inspectorReserved
        return inVertical && inHorizontal
    }
}
