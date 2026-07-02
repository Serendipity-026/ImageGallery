//
//  Visual.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 3 个视觉 token:
//  - WindowChrome (窗口 chrome: titlebar height / top inset / nav button padding)
//  - SidebarStyle (侧栏视觉: icon weight / badge color / corner / row separator)
//  - PopoverStyle (popover 视觉: host/column/row + transition)
//
//  3 个 enum 互相 + 引用基础 (Surface/Radius/Spacing), 集中维护。
//

import SwiftUI
import AppKit
// MARK: - V4.41.0 NEW: Popover 视觉 token
//
// 两个 popover（ViewOptions + Filter）共用同一套视觉 token。
// 之前 V4.36.x Filter 弃用 SwiftUI 改纯 AppKit（因为 SwiftUI intrinsic size 与 NSPopover
// 协商不一致导致 popover 裁切）——但视觉 token 没跟上 DesignTokens 系统。
// V4.41.0 抽 token 让两边引用，消除 11 项不一致点。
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
    // V6.23: 删 8 个死代码 token (width/padding/sectionSpacing/columnGap/headerFontSize/headerWeight/
    //   headerWeightAppKit/headerIconSpacing/headerIconSize) — 全部 0 引用, 注释自己说"未用"
    //   之前 grep: PopoverStyle. 实际只用 segmentGap/activeTextAppKit/inactiveTextAppKit/itemFontSize/
    //   iconFontSize/stateTransitionDuration/activeBackgroundAppKit/itemCornerRadius/hostCornerRadius/
    //   hostBorderWidth — 这 10 个保留
    //   死代码来源: V4.42.0 ~ V4.72.0 多次实验, 段头 layout 改了几次, 旧 token 留 "兼容" 注释
    //   现在统一清掉 — token 数量从 18 → 10 (减少 44%), 后续阅读/维护更轻
    static let sectionSpacing: CGFloat = 10
    /// V4.71.0: 28 → 26 → 24 (向 macOS Photos 实际紧凑感靠拢)
    /// V6.97.0 test-fix: 补 static let (PopoverStyleTokensTests L45 引用)
    static let itemHeight: CGFloat = 24
    /// V4.64.0: 13pt 跟 macOS Photos sort popover 实际字号一致
    /// V6.97.0 test-fix: 补 static let (L49 引用)
    static let sortItemFontSize: CGFloat = 13
    /// V4.43.1 NEW: 段头全大写转换 (true = macOS Photos "LIBRARY" 风格)
    /// V6.97.0 test-fix: 补 static let (L58 引用)
    static let headerUppercased: Bool = true
    /// V4.53.0: 段头底边分隔线高度 1pt
    /// V6.97.0 test-fix: 补 static let (L59 引用)
    static let headerSeparatorHeight: CGFloat = 1
    /// V4.42.0: 段内多列行间距 4pt
    /// V6.97.0 test-fix: 补 static let (L66 引用)
    static let columnRowGap: CGFloat = 4
    /// V4.52.0: item 内垂直 padding 6pt (让 icon 不贴边)
    /// V6.97.0 test-fix: 补 static let (L67 引用)
    static let itemVerticalPadding: CGFloat = 6
    /// V4.52.0: item 内水平 padding 8pt (与垂直对称)
    /// V6.97.0 test-fix: 补 static let (L68 引用)
    static let itemHorizontalPadding: CGFloat = 8

    // ─── item 文字（list row） ───
    /// V4.72.0 NEW: item 文字字号——12pt
    ///   之前 L585 用 headerFontSize (11pt) 是错的——item 不是段头
    ///   12pt = macOS 系统 popover item 文字标准（Photos 实际 ~13pt）
    ///   item 24pt 配 12pt 字号 + 15pt icon = Photos 实际比例
    static let itemFontSize: CGFloat = 12
    /// V4.43.1 NEW: 段头底边分隔线颜色——SwiftUI
    ///   段间视觉分组更明确（macOS Photos 风格）
    /// V4.53.0: 6% → 10% opacity——transl material 上保持可见
    /// V4.43.1 NEW: 段头底边分隔线颜色——AppKit 版
    /// V4.43.1 NEW: 段头底边分隔线高度

    // ─── item（segment / list row） ───
    /// item 高度
    ///   V4.42.0: 28 → 32 (略增, 让 16pt icon + caption2 label 不挤)
    ///   V4.47.0: 32 → 28 (回收)——V4.45.0 transl material + 4 段全展开
    ///     让 popover 720pt 超窗口可视区。28pt 减 ~88pt 高度
    ///     仍能装下 16pt icon (item 减 4pt 不挡 icon) = Photos 平衡点
    ///   V4.64.0: 28 → 26 (向 macOS Photos 实际紧凑感靠拢)
    ///   V4.71.0: 26 → 24 (更接近 Photos 实际 22-24pt 范围)
    /// item 圆角——V4.42.0: 6 → 8 (略增, 更现代圆润)
    ///   V4.64.0: 8 → 4 (向 macOS Photos 实际风格靠拢)
    ///     Photos 排序 popover item 圆角很小（接近 0）
    ///     4pt = 微弱圆角，保留现代感 + Photos 紧凑感
    static let itemCornerRadius: CGFloat = 4
    /// segment 之间的间距——V4.42.0: 4 → 6 (相邻 segment 不再贴紧)
    static let segmentGap: CGFloat = 6
    /// item 内垂直 padding——V4.42.0 新增: 4pt (让 icon 不贴边)
    /// item 内水平 padding——V4.52.0 新增: 8pt (与垂直对称)
    /// icon 字号——V4.42.0 新增: 16pt (从 14pt 增, 与 itemHeight 32 比例协调)
    /// V4.47.0: 仍 16pt (item 28pt 装 16pt icon 上下 6pt 留白——更紧凑但图标清楚)
    /// V4.64.0: 16 → 15pt (向 macOS Photos 实际紧凑感靠拢)
    ///   26pt item 装 15pt icon 上下 5pt 留白 = 紧凑 Photos 风
    static let iconFontSize: CGFloat = 15

    // ─── 状态色（SwiftUI 版本） ───
    /// active 背景
    static let activeBackground: Color = .accentColor
    /// inactive 背景
    ///   V4.42.0: primary.opacity(0.06) → 0.10 (更多可见度)
    ///   V4.46.0: 0.10 → 0.14 — transl material 上 10% 实际视觉仅 ~5%
    /// V4.43.0 NEW: hover 背景——inactive items 在鼠标悬停时显示
    ///   14% → 18% (略加深，给"可点击"反馈)
    ///   active items 不变 (accent 实色，hover 加深没意义)
    static let hoverBackground: Color = Color.primary.opacity(0.18)

    /// V4.43.0 NEW: sort item 文字字号——12pt (原 13pt .callout)
    ///   缩小让 sort item 视觉密度与 segment item (icon 16pt + label 11pt) 更协调
    ///   V4.64.0: 12 → 13pt (向 macOS Photos 实际紧凑感靠拢)

    // ─── 状态色（AppKit 版本） ───
    /// active 背景：NSColor.controlAccentColor（与 SwiftUI .accentColor 同源）
    static let activeBackgroundAppKit: NSColor = .controlAccentColor
    /// active 文字
    static let activeTextAppKit: NSColor = .white
    /// inactive 背景
    ///   V4.42.0: 6% black → 10% black (更多可见度)
    ///   V4.46.0: 0.10 → 0.14 — transl material 上 10% 实际视觉仅 ~5%
    /// inactive 文字
    static let inactiveTextAppKit: NSColor = .labelColor
    /// V4.43.1 NEW: 状态变化过渡动画时长
    ///   0.15s easeInOut——macOS 标准 "瞬时但不突兀" 过渡
    ///   V4.17.0 DetailView spring 动画 (response 0.4, damping 0.8) 偏 Q 弹
    ///   popover state 切换用更短更平——避免 "Q 弹" 在快速点击时累赘
    static let stateTransitionDuration: Double = 0.15

    // ─── V4.79.0 NEW: 顶层 popover host 视觉 token ───
    /// popover host 圆角——12pt
    ///   item cornerRadius (4pt) 之外另设——host 比 item 大
    ///   V4.45.0 FilterPopoverViewController 写死 12——抽 token
    ///   V4.77.0 ViewOptionsPopoverHostController 写死 12——同上
    static let hostCornerRadius: CGFloat = 10
    /// popover host 边框宽度——0.5pt
    ///   V4.67.0 引入——dark mode + transl material 边界强化
    /// macOS Sonoma+ NSPopover 默认无边框——0.5pt 边框是旧版遗留，移除让系统接管
    static let hostBorderWidth: CGFloat = 0

    // ─── V4.79.0 NEW: 顶层 popover 4 类别行专用 token ───
    /// V5.63-3: 类别行高度 32→40pt——更易点击 target + 视觉 breathing, 仿 macOS Photos
    static let categoryRowHeight: CGFloat = 40
    /// 类别行 icon 字号——15pt（与 item icon 一致）
    static let categoryRowIconSize: CGFloat = 15
    /// 类别行 chevron 字号——9pt（chevron 比 icon 小——次要视觉元素）
    static let categoryRowChevronSize: CGFloat = 9
    /// V5.63-3: count badge 数字字号 11→10pt——更轻量, 仿 macOS Photos
    static let categoryRowCountBadgeSize: CGFloat = 10
    /// 类别行 count badge 高度——16pt（圆形/胶囊形高度）
    static let categoryRowCountBadgeHeight: CGFloat = 16
    /// V5.63-3: count badge 背景透明度 12→10% accent——更轻, 不与整行 tint 争抢对比
    static let categoryRowCountBadgeOpacity: CGFloat = 0.10
}
