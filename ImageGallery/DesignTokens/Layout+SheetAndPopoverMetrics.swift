//
//  Layout+SheetAndPopoverMetrics.swift
//  DesignTokens
//
//  V6.167.2: 从 Layout.swift 抽 SheetMetrics + PopoverMetrics 2 个 enum 整块 (L17-L65) 到独立 file.
//  业务边界: UI 容器尺寸 (sheet/window + popover) — 跟 +LayoutMetrics 视图局部尺寸互补.
//
//  2 个 enum 合并 1 file 原因:
//  - SheetMetrics 28 行 + PopoverMetrics 7 行 = 35 行 enum 业务
//  - 都是 UI 容器尺寸, 业务概念相近 (sheet/popover 弹层)
//  - V6.95.4 同期引入, 合并后 50 行 file 跟其他拆分 file 大小一致
//
//  跟 V6.167.1 LayoutMetrics 范式 — 顶层 enum 整块抽, 跨 file extension 不能抽段.
//

import SwiftUI
// MARK: - V6.63 (P5.4): Sheet metrics — sheet / window 尺寸字面量收口
//
// 设计原则：
// - 集中所有跨文件复用 sheet / preview 尺寸 (频率 >= 3 的高频 token)
// - 单文件用一次的保留字面量 (低频 token 收口 ROI 低)
// - 用 static let width/height 而非 enum case (类型 CGFloat, 直接作 .frame 参数)
//
// 4 个高频 sheet 尺寸 (frequency >= 3)：
//   600×400 (preview) / 320×480 (preview) / 320×600 (空缺) / 220×600 (SidebarView preview)
//   (V6.98 删 TrashDetailView + MultiSelectDetailView, 320×600 暂空, 留给未来 batch sheet)
//

enum SheetMetrics {
    /// V6.63 NEW: 标准 sheet 内容尺寸 — 600 × 400
    ///   - EmptyStateView 4 个 preview (4 处)
    ///   - MarqueeHintView popover (1 处)
    static let standardWidth: CGFloat = 600
    static let standardHeight: CGFloat = 400

    /// V6.63 NEW: 紧凑 sheet 内容尺寸 — 320 × 480
    ///   - EmptyStateView preview (1 处)
    ///   - (V6.98 删 TrashDetailView, 1 处空缺, frequency 仍 >= 3 因为 EmptyStateView 4 preview 占 4 处)
    static let compactWidth: CGFloat = 320
    static let compactHeight: CGFloat = 480

    /// V6.63 NEW: 垂直 sheet 内容尺寸 — 320 × 600
    ///   - (V6.98 删 TrashDetailView + MultiSelectDetailView, 2 处空缺, frequency < 3)
    ///   - V6.98 评估: 降级为低频, 收口 ROI 低, 保留数值供未来 batch sheet
    static let tallWidth: CGFloat = 320
    static let tallHeight: CGFloat = 600

    /// V6.63 NEW: 侧栏 preview 尺寸 — 220 × 600
    ///   - SidebarView preview (1 处)
    static let sidebarPreviewWidth: CGFloat = 220
    static let sidebarPreviewHeight: CGFloat = 600
}

// MARK: - V6.95.4 (visual V-2.6): PopoverMetrics — popover 内部 padding/spacing 收口
//
// 用途: 4 个 popover (FilterPanel / FilterUnified / OptionList / SortField) 内部布局统一
// 范围: 3 类 (padding / sectionGap / rowHeight)
//
// V-2 阶段: 仅加 token, 4 个 popover 改写在 P2-3 (V-3 阶段)

enum PopoverMetrics {
    /// 12pt — popover 内容区外 padding (跟 Spacing.md 一致)
    static let padding: CGFloat = 12
    /// 28pt — popover row 高度 (跟 macOS 真版 NSPopover row 一致)
    static let rowHeight: CGFloat = 28
}
