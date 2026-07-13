//
//  Base+Effects.swift
//  DesignTokens
//
//  阴影和材质 token: ElevationStyle, Elevation, Material.
//

import SwiftUI
import AppKit

// MARK: - 阴影
//
// 4 个标准层级。取代直接 .shadow() 调用。
// 使用 NSColor.shadowColor 系统色 + 不同 alpha, 自动适配暗色模式。

struct ElevationStyle {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

enum Elevation {
    /// 极轻：缩略图、按钮的 resting 状态
    static let subtle  = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.08), radius: 2,  x: 0, y: 1)
    /// 标准：浮层 card / 选中态 thumbnail.
    /// 介于 subtle (resting) 和 prominent (popover) 之间.
    static let standard = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.12), radius: 4,  x: 0, y: 2)
    /// 强：hover 状态的缩略图.
    static let prominent = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.16), radius: 8, x: 0, y: 3)
    /// 极高：popover / sheet / context menu 等浮层.
    static let elevated = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.20), radius: 12, x: 0, y: 4)
    /// 兼容 alias, 旧调用点继续使用 elevated 语义.
    static let strong = elevated

    /// 拖拽预览强阴影, 表达元素被拿起的状态.
    static let dragging = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.30), radius: 8, x: 0, y: 3)

    /// 浮层极轻阴影, 用于 ImmersivePhotoView 右侧 inspector 等 system material 浮层.
    static let floating = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.04), radius: 2,  x: 0, y: 0)
    /// Toast 浮层阴影 (light).
    static let toastLight = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.15), radius: 8, x: 0, y: 3)
    /// Toast 浮层阴影 (dark), 暗色模式使用更深阴影.
    static let toastDark = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.40), radius: 12, x: 0, y: 3)
    /// Toast 浮层阴影, 调用方传 environment(\.colorScheme) 拿到的 ColorScheme.
    static func toast(for colorScheme: ColorScheme) -> ElevationStyle {
        colorScheme == .dark ? toastDark : toastLight
    }
}
// MARK: - 材质 token

enum Material {
    /// drop overlay 背景（半透明 + blur）
    ///   .regularMaterial: 全屏 overlay 需要视觉重量抢眼, 不调 .bar
    static let dropOverlay: AnyShapeStyle = AnyShapeStyle(.regularMaterial)
}
