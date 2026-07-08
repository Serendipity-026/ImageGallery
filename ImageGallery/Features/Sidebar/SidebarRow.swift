//
//  SidebarRow.swift
//  ImageGallery
//
//  V3.5.8 侧栏精修：自定义 row 组件。
//  Photos.app + Finder 混合风格：hover 浅背景 + 选中 accent 圆角。
//  V6.463: source-list 原生化 — hover 不缩放, a11y label 保留行名而不是只暴露计数。
//
//  V4.1.0 B: 选中态加粗（视觉锤）
//  V4.6.0: token 化 + 行高统一 28pt + label 字号 13pt
//    - 之前 .callout (16pt) 太大，sidebar 显得拥挤
//    - 显式 .frame(height: 28) 替代隐式 padding 算高
//    - 所有视觉常量改用 SidebarStyle.* token
//    - 选中背景从 0.10 → 0.12（Surface.selected 同步升级）
//
//  设计原则（V4.4.5 浅框教训）：
//  - 无 resting shadow / hover shadow——纯 background 颜色变化区分状态
//  - 背景 inset 4pt 让"胶囊"不贴侧栏边缘（macOS 标准）
//

import SwiftUI

/// 侧栏 item row
/// - 默认：无背景，secondary 色图标 + primary 色 85% 文字
/// - hover：SidebarStyle.hoverBackground 浅背景 + 100% 文字
/// - 选中：SidebarStyle.activeBackground 圆角背景（0.12 accent）+ accent 色加粗文字
struct SidebarRow: View {
    let icon: String
    let iconColor: Color?
    let label: String
    let count: Int?
    let isSelected: Bool
    let action: () -> Void
    // V6.P6.1 (Phase 6 sidebar/trash 打磨, 2026-07-07): 可选副标题 — 给 Trash 行显示 retentionDays
    //   改前: 所有 sidebar row 1 行 28pt 高, label + count — info 量有限
    //   改后: 加可选 subtitle: String? 字段, 非 nil 时 row 内容加副 caption (iOS style "icon + 2 line text")
    //         row 高保持 28pt 不变 (compact, 跟 Photos 真版 sidebar 单行 row 一致), subtitle 仅在 label 旁加 secondary tooltip
    //         这里用更 subtle 方案: subtitle 走 .help tooltip, 不破坏 28pt 单行 row 视觉
    //   实现: 副 caption 加到 count 旁, 但只在 subtitle != nil 时渲染 — 跟 Photos 真版 Trash 行 "Recently Deleted (30 days)" 一致
    let subtitle: String?

    // V6.P6.1: 默认 backward-compatible init (subtitle 缺省 nil)
    init(icon: String, iconColor: Color?, label: String, count: Int?, isSelected: Bool, action: @escaping () -> Void) {
        self.init(icon: icon, iconColor: iconColor, label: label, count: count, isSelected: isSelected, subtitle: nil, action: action)
    }

    init(icon: String, iconColor: Color?, label: String, count: Int?, isSelected: Bool, subtitle: String?, action: @escaping () -> Void) {
        self.icon = icon
        self.iconColor = iconColor
        self.label = label
        self.count = count
        self.isSelected = isSelected
        self.subtitle = subtitle
        self.action = action
    }

    @State private var isHovered = false
    // V6.32.1: 暗色模式感知 — selected/selectedStrong opacity 在 light/dark 不同
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: SidebarStyle.rowIconTextSpacing) {
                // 图标——V4.6.0 用 token 化字号/字重/框架宽度
                // V6.96.33 (P2-18 polish): 选中态切换 icon bounce 视觉锤
                //   之前: isSelected 变化切 iconColor (.secondary → .accent), spring 动画已有
                //     但 SF Symbol 本身 0 动画 — 视觉锤仅靠颜色 + spring
                //   Photos 真版 (macOS Sonoma+) sidebar row selected 切换: SF Symbol 微弹
                //     icon 从 outline (.secondary) 切到 fill (.accent) 时 bounce 反馈
                //   改: Image 加 .symbolEffect(.bounce.down, value: isSelected)
                //     选中态变化触发 bounce — 视觉锤强化"已选中"
                //   性能: 0 开销 (Spring 动画已有, symbolEffect 0 成本)
                //   注: SidebarRow 是 sidebar 内部组件, bounce 仅在 select/deselect 时触发
                Image(systemName: icon)
                    .font(Typography.sidebarIcon)
                    .foregroundStyle(currentIconColor)
                    .frame(width: SidebarStyle.iconFrameWidth)
                    .symbolEffect(.bounce.down, value: isSelected)

                // 文字——V4.6.0 label 字号 16pt callout → 13pt system
                Text(label)
                    .font(isSelected ? SidebarStyle.labelSelectedFont : SidebarStyle.labelFont)
                    .foregroundStyle(currentLabelColor)
                    .lineLimit(1)

                Spacer(minLength: SidebarStyle.rowTextCountSpacing)

                // 计数——V4.6.0 用 SidebarStyle.countFont token
                // V6.32.1: 暗色下 opacity 从 0.7 → 0.85 (.secondary 在暗色下更暗, 0.7 太弱看不清)
                // V6.95 B: count == 0 时不显示 (避免视觉噪音, 跟 Photos 真版一致)
                // V6.95 D: count.formatted(.number) 千分位 (1234 → "1,234", 大库易读)
                if let count = count, count > 0 {
                    Text(count.formatted(.number))
                        .font(SidebarStyle.countFont)
                        .foregroundStyle(currentCountColor)
                }
                // V6.P6.1: subtitle — 可选副 caption, e.g. Trash 行 "30 天"
                //   视觉: row 不再撑高 (28pt 不变), subtitle 跟 count 同列 (替代 Text + Text 紧凑布局)
                //   配色: .tertiary (更低对比) 让 subtitle 视觉退后 — Photos 真版副 caption 范式
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .fixedSize()
                }
            }
            // V4.6.0: 显式 .frame(height: 28) 统一行高
            .frame(height: SidebarStyle.rowHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SidebarStyle.rowHorizontalPadding)
            .background(
                RoundedRectangle(cornerRadius: SidebarStyle.rowCornerRadius)
                    .fill(backgroundColor)
                    // 让背景不到边缘 4pt——macOS 标准"胶囊"风格
                    .padding(.horizontal, SidebarStyle.rowBackgroundInset)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        // V3.6.41: 升级 hover/选中 动画到 spring（统一 cell 动画风格）
        .animation(Animations.springGentle, value: isHovered)
        .animation(Animations.springGentle, value: isSelected)
        // V6.463: 移除 hover scale — macOS source list hover 只改变背景, 不改变行尺寸/位置。
        // V6.22.2 (P2 #8): VoiceOver 标签 — 之前 0 标签, 盲人用户不能用
        //   - label: sidebar item 名称 + count ("图库 50 张")
        //   - hint: "显示所有照片" / "筛选重复图" 等 role 描述
        //   - value (选中): "已选中" / "未选中" 让用户感知状态
        .accessibilityLabel(Self.accessibilityLabel(label: label, count: count))
        .accessibilityHint(accessibilityHint)
        .accessibilityValue(isSelected ? Copy.accessibilitySelected : Copy.accessibilityUnselected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// V6.P3.3 (Phase 3 sidebar 打磨, 2026-07-07): k-format 静态 helper
    ///   - 999 → "999" (3 位以下原样, 不缩写)
    ///   - 1_234 → "1.2K", 12_345 → "12K", 123_456 → "123K" (1 位小数; >=10K 时省小数)
    ///   - 1_234_567 → "1.2M", 12_345_678 → "12M" (同规则套到 M)
    ///   - 跟 macOS Photos 真版 sidebar / Finder 计数范式一致
    static func formatCount(_ count: Int) -> String {
        let n = Double(count)
        if count < 1_000 { return "\(count)" }
        if count < 10_000 {
            let s = String(format: "%.1fK", n / 1_000)
            return s.replacingOccurrences(of: ".0K", with: "K")
        }
        if count < 1_000_000 { return String(format: "%.0fK", n / 1_000) }
        let s = String(format: "%.1fM", n / 1_000_000)
        return s.replacingOccurrences(of: ".0M", with: "M")
    }

    /// VoiceOver / Appshot 主名称。
    /// 有计数时仍保留行名, 避免 a11y 树里只出现 "758" 而丢失 "全部"。
    static func accessibilityLabel(label: String, count: Int?) -> String {
        guard let count, count > 0 else { return label }
        return "\(label), \(count.formatted(.number))"
    }

    /// 背景色：选中 > hover > 默认
    /// macOS 标准 sidebar 选中态——NSColor.alternateSelectedControlBackgroundColor 系统实色
    private var backgroundColor: Color {
        if isSelected { return SidebarStyle.activeBackground(for: colorScheme) }
        if isHovered { return SidebarStyle.hoverBackground }
        return .clear
    }

    /// 计数 text 颜色：选中 → accent (跟 macOS Sonoma+ 真版一致), 默认 → secondary.opacity
    /// V6.96: 选中色改 .accentColor — 之前 .white 适配旧灰色 activeBackground
    ///   现在 activeBackground 改 accentColor.opacity(0.15), label/icon 都用 .accentColor, count 同步
    private var currentCountColor: Color {
        if isSelected { return SidebarStyle.labelActive }
        return colorScheme == .dark ? Color.secondary.opacity(0.85) : Color.secondary.opacity(0.7)
    }

    /// label 颜色：选中 > hover > 默认——选中时用 white（系统标准）
    private var currentLabelColor: Color {
        if isSelected { return SidebarStyle.labelActive }
        if isHovered { return SidebarStyle.labelHover }
        return SidebarStyle.labelDefault
    }

    /// icon 颜色：显式 iconColor (tag/智能 folder) > 选中 accent > hover primary > 默认 secondary
    /// V6.96.22 (P2-6 polish): 3 态视觉锤 — idle(灰) / hover(黑) / selected(accent 彩)
    ///   之前: hover/selected 都用 iconActive = .accentColor — 视觉过激, hover 闪彩色
    ///   Photos 真版 (macOS Sonoma+) sidebar: idle → hover → selected 3 态递进
    ///   改: 拆 iconHover = .primary (跟 labelDefault 同色, 视觉权重平衡)
    ///     selected 仍用 iconActive = .accentColor (视觉锤保留)
    ///   显式 iconColor 优先级最高 (tag/智能 folder) — 保持原色不变
    private var currentIconColor: Color {
        if let iconColor { return iconColor }
        if isSelected { return SidebarStyle.iconActive }
        if isHovered { return SidebarStyle.iconHover }
        return SidebarStyle.iconDefault
    }

    /// V6.22.2 (P2 #8): VoiceOver hint — 描述 sidebar item 角色 (display all / filter / etc.)
    ///   简单 fallback: "显示 sidebar item" + icon name 让盲人用户理解操作
    ///   V6.37.4: 走 Copy.sidebarRowShowLabel(name:) — printf %@ 而非 Swift 插值
    private var accessibilityHint: String {
        Copy.sidebarRowShowLabel(label)
    }
}
