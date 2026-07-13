//
//  Layout+WindowModeMetrics.swift
//  DesignTokens
//
//  窗口模式指标: viewerOnly, immersive chrome, overlay, auto-hide, retry button.
//

import SwiftUI
// MARK: - 窗口模式指标

enum WindowModeMetrics {
    /// viewerOnly 模式下的图片 padding
    static let viewerImagePadding: CGFloat = 40

    // 沉浸式 top/bottom chrome padding.
    // top 更紧凑; bottom 含翻页箭头、索引和进度条, 需要更宽水平空间避免拥挤.

    /// 顶部 chrome 内距——上下 (文件名 + 关闭按钮)
    static let immersiveTopVerticalPadding: CGFloat = 8
    /// 顶部 chrome 内距——左右
    static let immersiveTopHorizontalPadding: CGFloat = Spacing.lg
    /// 底部 chrome 内距——上下 (翻页箭头 + 索引 + 进度条)
    static let immersiveBottomVerticalPadding: CGFloat = 10
    /// 底部 chrome 内距——左右 (宽于顶部, 因为有 3 段内容)
    static let immersiveBottomHorizontalPadding: CGFloat = 32
    /// 顶部 chrome 外距——左右 (屏幕边缘到 pill 的距离)
    static let immersiveTopOuterHorizontal: CGFloat = Spacing.xxl
    /// 顶部 chrome 外距——上, 接近贴顶的浮岛风格.
    static let immersiveTopOuterTop: CGFloat = 12
    /// 底部 chrome 外距——左右, 与顶部 chrome 保持视觉宽度节奏.
    static let immersiveBottomOuterHorizontal: CGFloat = Spacing.xxl
    /// 底部 chrome 外距——下, 跟顶 chrome 对称.
    static let immersiveBottomOuterBottom: CGFloat = 12

    // 详情浮层视觉 token: 浮在大图右侧, 不挤压大图.
    // 3 档响应式宽度: 窗口 >= 1400 用 ideal, 1000...1400 用 compact, < 1000 隐藏.

    /// 浮层理想宽度（窗口 ≥ 1400）
    static let immersiveOverlayIdealWidth: CGFloat = 360
    /// 浮层紧凑宽度（窗口 1000~1400）
    static let immersiveOverlayCompactWidth: CGFloat = 280
    /// 浮层响应式断点（≥ 此值用 idealWidth）
    static let immersiveOverlayWideBreakpoint: CGFloat = 1400
    /// 浮层响应式断点（< 此值隐藏浮层, 1000~wide 用 compact）
    static let immersiveOverlayCompactBreakpoint: CGFloat = 1000
    /// 浮层跟屏幕边缘的距离 (right / top / bottom)
    static let immersiveOverlayEdgePadding: CGFloat = 16

    /// chrome 自动隐藏延迟（秒）
    static let chromeAutoHideDelay: TimeInterval = 0.5

    // 大图加载 retry 按钮尺寸
    /// retry 按钮高度
    static let retryButtonHeight: CGFloat = 32
    /// Viewer toolbar 高度.
    static let viewerToolbarHeight: CGFloat = 32
}
