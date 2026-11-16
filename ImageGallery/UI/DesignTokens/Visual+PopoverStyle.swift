//
//  Visual+PopoverStyle.swift
//  DesignTokens
//
//  Popover 视觉 token: item, state colors, state transition, host, category rows.
//

import SwiftUI

// MARK: - Popover 视觉 token
//
// 两个 popover（ViewOptions + Filter）共用同一套视觉 token。
// SwiftUI / AppKit 双实现各自引用同一语义参数, 避免视觉分叉。
//
// 设计原则：
// - 段头：caption2 + uppercase + secondary（macOS Photos 标准）
// - item：28pt 居中高度（Photos 风格 44pt 太舒展，toolbar 风格 22pt 太紧凑）
// - 状态：active = accent + 白字；inactive = 6% primary 底 + primary 字
// - 暗色：全用系统色 token，自动适配
//
// SwiftUI / AppKit 双实现：ViewOptions 用 SwiftUI（popoverSegmentItem 风格），
// Filter 用 AppKit（NSButton + bezel）——token 字段两套并存，避免来回转换。

enum PopoverStyle {
    static let sectionSpacing: CGFloat = 10
    /// Item height for compact popover rows.
    static let itemHeight: CGFloat = 24
    /// Sort row text size.
    static let sortItemFontSize: CGFloat = 13
    /// 段头全大写转换 (true = macOS Photos "LIBRARY" 风格)
    static let headerUppercased: Bool = true
    /// 段头底边分隔线高度.
    static let headerSeparatorHeight: CGFloat = 1
    /// 段内多列行间距.
    static let columnRowGap: CGFloat = 4
    /// Item 内垂直 padding, 让 icon 不贴边.
    static let itemVerticalPadding: CGFloat = 6
    /// Item 内水平 padding.
    static let itemHorizontalPadding: CGFloat = 8

    // ─── item 文字（list row） ───
    /// Item 文字字号.
    static let itemFontSize: CGFloat = 12

    // ─── item（segment / list row） ───
    /// item 高度
    /// 4pt = 微弱圆角, 保留现代感 + Photos 紧凑感.
    static let itemCornerRadius: CGFloat = 4
    /// Segment 之间的间距.
    static let segmentGap: CGFloat = 6
    /// Icon 字号, 与紧凑 item height 保持比例.
    static let iconFontSize: CGFloat = 15

    // ─── 状态色（SwiftUI 实现） ───
    /// active 背景
    static let activeBackground: Color = .accentColor
    /// inactive 背景
    /// Hover 背景: inactive items 在鼠标悬停时显示; active items 保持 accent 实色.
    static let hoverBackground: Color = Color.primary.opacity(0.18)

    // ─── 状态色（AppKit 实现） ───
    /// active 背景：NSColor.controlAccentColor（与 SwiftUI .accentColor 同源）
    static let activeBackgroundAppKit: NSColor = .controlAccentColor
    /// active 文字
    static let activeTextAppKit: NSColor = .white
    /// inactive 背景
    /// inactive 文字
    static let inactiveTextAppKit: NSColor = .labelColor
    /// 状态变化过渡动画时长, 短而平, 适合快速点击.
    static let stateTransitionDuration: Double = 0.15

    // ─── 顶层 popover host 视觉 token ───
    /// popover host 圆角——10pt
    ///   item cornerRadius (4pt) 之外另设——host 比 item 大
    ///   Shared host radius for custom popover-style surfaces.
    static let hostCornerRadius: CGFloat = 10
    /// popover host 边框宽度——0（无边框）
    /// macOS Sonoma+ NSPopover 默认无边框——旧版 0.5pt 边框已移除，交给系统接管
    static let hostBorderWidth: CGFloat = 0

    // ─── 顶层 popover 4 类别行专用 token ───
    /// 类别行高度.
    static let categoryRowHeight: CGFloat = 40
    /// 类别行 icon 字号——15pt（与 item icon 一致）
    static let categoryRowIconSize: CGFloat = 15
    /// 类别行 chevron 字号——9pt（chevron 比 icon 小——次要视觉元素）
    static let categoryRowChevronSize: CGFloat = 9
    /// Count badge 数字字号.
    static let categoryRowCountBadgeSize: CGFloat = 10
    /// 类别行 count badge 高度——16pt（圆形/胶囊形高度）
    static let categoryRowCountBadgeHeight: CGFloat = 16
    /// Count badge 背景透明度, 保持轻量, 不与整行 tint 争抢对比.
    static let categoryRowCountBadgeOpacity: CGFloat = 0.10
}
