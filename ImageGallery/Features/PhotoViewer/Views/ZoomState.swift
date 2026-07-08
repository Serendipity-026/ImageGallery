//
//  ZoomState.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  大图查看页缩放状态 (fit / actualSize / custom 三态 + 连续 zoomScale + panOffset)
//
//  搬迁来源:
//    - Features/Detail/ImmersivePhotoView+ZoomState.swift:14-40
//      (var isZoomed + var zoomPercentText)
//    - ImmersivePhotoView.swift @State zoomScale / panOffset / lastZoomScale
//
//  现状 (V6.447): 单一连续 zoomScale, 双击 fit↔2x (V6.421 取消, 双击 no-op)
//  目标 (方案 C):
//    - ZoomMode 三态 enum: .fit / .actualSize / .custom
//    - fitScale: 由 imageGlobalFrame + containerSize 实时算 (Controller 写)
//    - 双击切 fit ↔ actualSize (100%), 锚点在点击位置 (zoom-to-cursor)
//    - Z 键 fit ↔ actualSize
//    - ⌘0 reset to .fit
//    - 滚轮缩放保持 V6.440 imageGlobalFrame 算法
//
//  兼容性保证 (V6.435 P2.11 + V6.437 + V6.440):
//    - 缩放范围 1x ~ 8x, spring 0.4s 回弹
//    - pan 边界 clamp (在 ZoomController.clampPan)
//    - % chip 智能 step (100/200/300/400 → 整数%, 1.0 → "Fit")
//

import CoreGraphics
import Foundation
import SwiftUI

/// 大图查看页缩放状态
/// 字段集合:
///   - mode: fit / actualSize / custom 三态
///   - scale: 实际缩放倍率 (1.0 = fit, 跟 fitScale 相除得 ratio)
///   - panOffset: 缩放后平移偏移 (zoomScale <= 1.01 时无意义)
///   - lastScale: MagnificationGesture start state (iOS 风格)
struct ZoomState: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        case fit
        case actualSize
        case custom
    }

    var mode: Mode = .fit
    var scale: CGFloat = 1.0
    var panOffset: CGSize = .zero
    var lastScale: CGFloat = 1.0

    /// 是否处于放大状态 — chrome 翻页/手势禁用判断
    var isZoomed: Bool { scale > 1.01 }

    /// 缩放百分比文本 (Photos 真版: 100% ↔ Fit 显示策略)
    /// - 1.0 → "Fit" (mode = .fit)
    /// - 1.0 → "100%" (mode = .actualSize, 区别视觉)
    /// - 整数 200/300/.../800 → "200%" / "300%" / ...
    /// - 其他 (1.25x / 1.5x / 1.875x 等) → 普通百分比
    var percentText: String {
        let pct = Int((scale * 100).rounded())
        if mode == .fit { return "Fit" }
        if mode == .actualSize { return "100%" }
        if pct % 100 == 0 { return "\(pct)%" }
        return "\(pct)%"
    }

    /// 切到 fit 状态 — 清 pan, scale = 1, mode = .fit
    mutating func resetToFit() {
        mode = .fit
        scale = 1.0
        panOffset = .zero
        lastScale = 1.0
    }

    /// 切到 actualSize 状态 — 清 pan, scale = 1, mode = .actualSize
    /// (注意: scale 仍是 1.0, 但 mode 不同 → percentText 显示 "100%")
    mutating func resetToActualSize() {
        mode = .actualSize
        scale = 1.0
        panOffset = .zero
        lastScale = 1.0
    }
}
