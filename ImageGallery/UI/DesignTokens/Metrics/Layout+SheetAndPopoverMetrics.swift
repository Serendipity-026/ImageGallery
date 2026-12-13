//
//  Layout+SheetAndPopoverMetrics.swift
//  DesignTokens
//
//  UI 容器尺寸: sheet/window previews and popover layout metrics.
//

import SwiftUI
// MARK: - Sheet metrics
//
// 设计原则：
// - 集中所有跨文件复用 sheet / preview 尺寸 (频率 >= 3 的高频 token)
// - 单文件用一次的保留字面量 (低频 token 收口 ROI 低)
// - 用 static let width/height 而非 enum case (类型 CGFloat, 直接作 .frame 参数)
//
// 2 个高频 sheet 尺寸：
//   600×400 (preview) / 320×480 (preview)
//

enum SheetMetrics {
    /// 标准 sheet 内容尺寸 — 600 × 400
    ///   - EmptyStateView 4 个 preview (4 处)
    ///   - MarqueeHintView popover (1 处)
    static let standardWidth: CGFloat = 600
    static let standardHeight: CGFloat = 400

    /// 紧凑 sheet 内容尺寸 — 320 × 480
    ///   - EmptyStateView preview
    static let compactWidth: CGFloat = 320
    static let compactHeight: CGFloat = 480
}

// MARK: - Popover metrics
//
// 用途: SwiftUI 浮层 (FilterPanel / ImportSessionBanner) 的内容 padding 统一。
// 原 AppKit option-list / sort-field 弹层已由系统控件取代，不再对应独立实现。

enum PopoverMetrics {
    /// 12pt — popover 内容区外 padding (跟 Spacing.md 一致)
    static let padding: CGFloat = 12
}
