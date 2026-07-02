//
//  Visual+SidebarStyle.swift
//  DesignTokens
//
//  V6.154.2: 抽 enum SidebarStyle → 独立 file
//    - 侧栏视觉 token: row / icon / label / 状态色 / item / category row
//    - 跟 V6.144 Copy 范式一致: 纯顶层 enum 整块抽到独立 file
//    - 主 file Visual.swift 274 → 154 (-120 行, -44%)
//    - 业务 0 改动, 引用方 SidebarStyle.rowHeight / SidebarStyle.activeBackground 等不变
//

import SwiftUI

// MARK: - V4.6.0 NEW: 侧栏视觉 token
//
// 设计原则：
// - 行高 28pt 是 macOS Photos / Finder 侧栏标准
// - 字号 13pt label + 11pt count 平衡"内容可读性"与"密度"
// - 智能 folder icon 用语义色——一眼区分内容类型（重复/最近/大图/收藏/最近删除）
// - 选中态高亮 0.12 opacity——比 hover (0.04) 强 3 倍，视觉锤足够
//
// 与 V4.4.5 cell 浅框教训呼应：sidebar 不放 resting shadow、不放 hover shadow，
// 仅靠 background 颜色变化区分状态——避免 5 个浅框真凶链

enum SidebarStyle {
    // ─── 行 (row) ───
    /// 行高——macOS Photos / Finder 侧栏标准
    static let rowHeight: CGFloat = 28
    /// 行内左右 padding（视觉上不到侧栏边缘，配合背景 padding 形成 inset 效果）
    static let rowHorizontalPadding: CGFloat = 8
    /// 行背景外侧 padding（让背景不到侧栏边缘 4pt，macOS 标准风格）
    static let rowBackgroundInset: CGFloat = 4
    /// 行圆角——用 Radius.sm (6pt) 与其他 UI 组件统一
    static let rowCornerRadius: CGFloat = Radius.sm
    /// 行内 icon↔text 间距
    static let rowIconTextSpacing: CGFloat = 8
    /// 行内 text↔count 最小间距
    static let rowTextCountSpacing: CGFloat = 4

    // ─── 图标 (icon) ───
    /// icon 字号——与 label 字号 13pt 一致
    static let iconSize: CGFloat = 13
    /// icon 框架宽度（让所有 icon 对齐）
    static let iconFrameWidth: CGFloat = 18

    /// icon 字重——semibold, 跟 macOS 真版 sidebar 图标一致 (跟 labelSelectedFont 字重呼应)
    static let iconWeight: Font.Weight = .semibold

    // ─── 文字 (label + count) ───
    /// V6.96: 改 .body semantic — 13pt + 自动响应 Dynamic Type (跟 macOS 真版 sidebar 一致)
    /// V4.6.0 之前 .callout (16pt) 太大, V6.95 改 13pt 硬编码不响应 Dynamic Type
    /// 现在 .body macOS 默认 13pt, 大字号设置下自动放大
    static let labelFont: Font = .body
    /// label 选中态字重——加粗视觉锤 (macOS 真版 sidebar 选中 = semibold + tint color)
    static let labelSelectedFont: Font = .body.weight(.semibold)
    /// V6.96: count 改 .caption semantic — 12pt + 自动响应 Dynamic Type
    /// V6.95 改 12pt 硬编码不响应 Dynamic Type, 现在 .caption 12pt 默认
    /// .monospacedDigit() 保留 — count 数字宽度不抖动 (e.g. "9" vs "1234" 等宽)
    static let countFont: Font = .caption.monospacedDigit()

    // ─── 状态色 ───
    /// hover 背景色——Surface.hover 0.04
    static let hoverBackground: Color = Surface.hover
    /// V6.96: 选中背景色改 Color.accentColor.opacity(0.15) — 跟 macOS Sonoma+ Photos 真版 sidebar 一致
    ///   之前 NSColor.selectedContentBackgroundColor 是系统灰色, 跟 accentColor 脱钩
    ///   Photos 真版选中态用 accent color tint (半透明), 视觉跟当前 accent 主题一致
    ///   .opacity(0.15) 跟 macOS Sonoma+ List 选中态 tint alpha 一致
    static let activeBackground: Color = Color.accentColor.opacity(0.15)
    static func activeBackground(for colorScheme: ColorScheme) -> Color {
        activeBackground
    }
    /// 默认 label 颜色
    /// macOS 原生 sidebar 标签用 .labelColor（等价于 .primary），不做 0.85 降权
    static let labelDefault: Color = .primary
    /// hover label 颜色
    static let labelHover: Color = Color.primary
    /// V6.96: 选中 label 颜色 — 改 .accentColor (跟 macOS Sonoma+ 真版一致)
    ///   之前 .white 适配旧 NSColor.selectedContentBackgroundColor (灰色)
    ///   现在 activeBackground 改 accentColor.opacity(0.15) (彩色 tint), label 跟 icon 用 .accentColor 视觉统一
    static let labelActive: Color = .accentColor
    /// 默认 icon 颜色
    static let iconDefault: Color = Color.secondary
    /// V6.96.22 (P2-6 polish): hover icon 颜色 — 改 .primary (跟 labelDefault 同色)
    ///   之前: hover/selected 都用 iconActive = .accentColor
    ///     选中态切 accent 视觉锤强, 但 hover 也切 accent 视觉过激
    ///     鼠标在 row 上时 icon 闪一下变彩色 — 跟 Photos 真版 sidebar 范式不符
    ///   Photos 真版 (macOS Sonoma+): sidebar row hover icon 从 .secondary → .primary
    ///     跟 label 同色, 视觉权重平衡, 选中时才切 accent
    ///   改: 新增 iconHover = .primary, 选中态仍用 iconActive = .accentColor
    ///     视觉: idle(灰) → hover(黑) → selected(accent 彩色) — 3 态视觉锤清晰
    static let iconHover: Color = .primary
    /// V6.96: hover/选中 icon 颜色 — 改 .accentColor (跟 labelActive 一致)
    static let iconActive: Color = .accentColor

    // ─── section header ───
    /// V6.23 (文本 token 统一): section header 字号 12pt → 11pt
    ///   之前 12pt 跟行 label 13pt 差仅 1pt, 视觉上 header 跟 row 几乎平级
    ///   现在 11pt = 跟 countFont 同 size + uppercase + semibold 三重视觉锤区分 header vs row
    ///   跟 macOS Photos.app 实测比例一致 (header 11pt / row label 13pt / count 11pt)
    static let headerFont: Font = .system(size: 11, weight: .semibold)
    /// V6.23: section header 颜色 secondary @ 0.85 → 0.65
    ///   之前 0.85 跟 labelDefault 0.85 平级, header 视觉权重跟 row label 一样 → header 不像"次要"
    ///   现在 0.65 = header 是"分组标签", 比 row label 浅一档, 视觉层级清晰
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.65)——系统色自动适配暗色
    static let headerColor: Color = Color(nsColor: .tertiaryLabelColor)
    /// section header 上下 padding——视觉分组空间
    static let headerPaddingHorizontal: CGFloat = 12
    static let headerPaddingTop: CGFloat = 10
    // V6.54 (design polish): headerPaddingBottom 4 → 8 — 之前 4pt 太挤, section 之间视觉呼吸不足
    //   Photos 真版 section header 上下各有 8-12pt 留白, 让 '我的图馆 / 智能文件夹 / 我的文件夹 / 标签'
    //   之间有清晰分组感
    static let headerPaddingBottom: CGFloat = 8
    // V6.23: 删 headerFontSize + headerIconSize 死代码 (0 引用, 跟 SidebarSectionHeader 的 .font(headerFont) 重复定义)
    //   之前注释混乱: V4.48.0 改 11pt → 12pt, 跟 PopoverStyle 同名 token 撞名 — 全部清掉
    // V6.62 (P4.1): SidebarSectionHeader.swift 已删 — header* token 改用 DisclosureGroup 系统风格, 保留作未来扩展用

    // ─── 智能 folder icon 语义色 ───
    //
    // 一眼区分内容类型——不依赖文案理解
    // 色板：色相分散（HLS space 60°+ 间隔），避免混淆
    //
    /// 重复图——橙色（警示/注意）
    static let iconColorDuplicate: Color = .orange
    /// 最近 7 天——蓝色（新鲜/时间）
    static let iconColorRecent: Color = .blue
    /// 大图——紫色（文件体积/重量）
    static let iconColorLarge: Color = .purple
    // V5.8: 砍 iconColorFavorite——V5.7 砍 .favorites 侧边栏后无 caller
    //   收藏 = 评分 ≥ 5，由筛选 popover 体现
    /// 最近删除——橙色（警示，与重复图共用色族但更饱和）
    /// 条件：trashed > 0 时显示，空时不显示（保持简洁）
    static let iconColorTrash: Color = .orange
}
