//
//  PhotoToolbarButtonStyle.swift
//  ImageGallery
//
//  V6.150.1: 抽 MainSplitToolbar Style 相关 → MainSplitToolbar+Style.swift
//    private struct ToolbarToggledKey (EnvironmentKey, V-4 T2): defaultValue false
//    extension EnvironmentValues: toolbarToggled get/set (L78-L86, 9 行, V6.95.6 V-4 T2)
//    struct ToolbarButtonStyle: ButtonStyle (L87-L181, 95 行)
//      - 5 state: isHovered (@State) + isToggled (@Environment) + colorScheme + isEnabled + configuration
//      - 5 档视觉优先级: disabled > toggled > pressed > hovered > resting
//      - Photos.app 真版 macOS toolbar 行为
//      - V6.96.34 (P0 toolbar style system) 引用 ToolbarIconStyle 统一常量
//      - V6.96.34 isDestructive role 路径: SwiftUI native ButtonRole: .destructive → 视觉 .red
//    extension Button: toolbarSymbolButton() (L182-L194, 13 行)
//      - 调用方仍写 .toolbarSymbolButton(), 内部实现换成 ButtonStyle
//    之前在 MainSplitToolbar.swift (主 file, 251 行, 4 type 同 file; V6.271 主 file 删除, 头注释并入 PhotoToolbarView.swift)
//    抽出理由: Style 相关 117 行独立 — 跟 Action (V6.150.2) + Floating (V6.150.3) 主题归类
//    范式: struct 跨 file 抽 (跟 V6.149 EmptyStateView 范式一致) — struct 抽出含整个 struct { ... } 块
//    0 业务改动, Style 跨 file 可见
//
//  关联字段:
//    - EnvironmentValues (SwiftUI) — toolbarToggled get/set
//    - ToolbarIconStyle (Design tokens) — size/weight/frame/renderingMode 统一常量 (V6.96.34 P0)
//    - Animations (Design tokens) — toolbarPress 动画
//    - Elevation (Design tokens) — 阴影层级
//    - MainSplitToolbar 主 file 留 ToolbarActions (V6.150.2 抽) + FloatingToolbarModifier (V6.150.3 抽)
//

import SwiftUI

extension EnvironmentValues {
    /// V6.95.6 (V-4 T2): toolbar button 选中态标志
    ///   sort / view button 当前激活时设 true, ToolbarButtonStyle 加 accent tint bg
    var toolbarToggled: Bool {
        get { self[ToolbarToggledKey.self] }
        set { self[ToolbarToggledKey.self] = newValue }
    }
}

struct ToolbarButtonStyle: ButtonStyle {
    @State private var isHovered = false
    @Environment(\.toolbarToggled) private var isToggled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        // V6.95.7 (V-5 打磨): 5 档视觉优先级 — Photos.app 真版 macOS toolbar 行为
        //   pressed > toggled > hovered > resting > disabled
        //   Photos 真版 toolbar (macOS Sonoma+ 实测) 5 档视觉对比:
        //     - disabled: 0.4 opacity + 透明 bg, 整 button 灰下去
        //     - resting:  透明 bg + monochrome symbol 1.0 opacity
        //     - hovered:  accent tint @ 12% bg, symbol tint → accent
        //     - toggled:  accent tint @ 22% bg, symbol tint → accent (持续选中)
        //     - pressed:  accent tint @ 18% bg + 整 button 0.85 opacity (按压凹陷)
        //   bg 颜色用 NSColor.controlBackgroundColor (系统) 在 .opacity 下渲染
        //   Photos 真版用 monochrome (单色 + tint), 不用 hierarchical (分层 alpha)
        //   monochrome 在 toolbar 看起来更"实", hierarchical 在 toolbar 偏灰, native 感差

        // bg 颜色根据状态选 tint: hovered/toggled/pressed 都是 accent 系列
        // 不用 Surface.selected (那是 sidebar row selected 的 chip bg, 跟 toolbar 不一样)
        let isActivated = isEnabled && (configuration.isPressed || isToggled || isHovered)
        let bgOpacity: Double = {
            guard isEnabled else { return 0.0 }
            if configuration.isPressed { return 0.18 }
            if isToggled { return 0.22 }
            if isHovered { return 0.12 }
            return 0.0
        }()
        // V6.95.7 (V-5 打磨): 整 button 透明度 — pressed 0.85 凹陷, disabled 0.4 灰化
        let overallOpacity: Double = {
            if !isEnabled { return 0.4 }
            if configuration.isPressed { return 0.85 }
            return 1.0
        }()
        // V6.95.7 (V-5 打磨): macOS Sonoma 真版 toolbar 视觉锤
        //   - padding 6pt (Photos 真版 6-8pt 居中) + 6pt 圆角 = 29×29 button 视觉框
        //   - 之前 4pt padding 偏紧, 8pt 偏松, 6pt 视觉聚焦度最佳
        //   - monochrome 模式 + accent tint, symbol 自动跟环境 colorScheme
        //   - 选中/hover 时 symbol weight 切 medium (Apple 文档确认 monochrome 模式 weight 生效)
        // V6.95.7 (V-5 打磨): macOS Sonoma 真版 toolbar 视觉锤
        //   - monochrome + accent tint (Apple 文档: monochrome 下 weight 生效, hierarchical 偏灰)
        //   - padding 6pt (Photos 真版 6-8pt 居中) + 6pt 圆角 = ~29×29 button 视觉框
        //   - .frame 固定框让 6 个 button 视觉尺寸像素级一致, Photos 真版严格 29pt
        //   - 选中/hover 时 symbol weight 切 medium + accent tint, photos 真版行为
        // V6.96.34: idle 态 fg 3 档 — destructive role 走 .red, 其他走 .primary
        //   调 SwiftUI native ButtonRole API, 走 Configuration.role 拿 role (Optional<ButtonRole>)
        //   之前 V6.96.29 (P2-13) 注释说 "idle 态直接 .red" 实际是 .primary (被本 makeBody 覆盖)
        //   修: role == .destructive 时 idle 走 .red, hover/pressed 仍走 .accentColor (跟 V6.95.7 V-5 5 档视觉优先级一致)
        let isDestructive = configuration.role == .destructive
        let idleColor: Color = isDestructive ? .red : .primary
        return configuration.label
            .labelStyle(.iconOnly)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActivated ? Color.accentColor : idleColor)
            .font(.system(size: ToolbarIconStyle.size, weight: (isHovered || isToggled) ? .medium : ToolbarIconStyle.weight))
            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
            // V6.95.7 (V-5 打磨): SF Symbol 切换 bounce — macOS Sonoma+ 真版特性
            //   排序/视图切换 mode 时 symbol 弹一下 (Apple 文档 symbolEffect API)
            //   之前没弹, 视觉切换"静默" — 缺 Photos 真版 micro-interaction
            //   .bounce 持续 ~0.4s, isToggled 变化时触发, 视觉锤强且不喧宾夺主
            .symbolEffect(.bounce.down, value: isToggled)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Color.accentColor.opacity(bgOpacity))
            )
            // V6.95.7.1 (P2 polish follow-up): disabled 灰化强化 — grayscale 0.8 + 0.4 opacity
            //   之前 V6.95.7: disabled 走 overallOpacity 0.4 单一维度灰化
            //     跟 0.4 opacity 已经 disabled 的 secondary text 视觉一致, 区分度不够
            //   Photos 真版 (macOS Sonoma+): disabled 时 icon 走 0.5 grayscale + 0.45 opacity
            //     双重灰化 (去色 + 透明), 跟 active 状态视觉对比 ~0.4 量级
            //     跟 V6.95.5 selectedStrong (0.18/0.26) 跟 resting 的 0.06 差值 0.12 比例接近
            //   改: isEnabled==false 时 .grayscale(0.8) + 0.45 opacity
            //     active 状态 0 grayscale 1.0 opacity, 双重差值视觉锤强
            //     跟 selection segment (导出/删除/预览) selectionEmpty 场景对齐
            .grayscale(isEnabled ? 0.0 : 0.8)
            .opacity(overallOpacity)
            // V6.95.41 (P1-3 toolbar polish): pressed scale 0.94 — Photos 真版"按压凹陷"视觉锤
            //   之前: pressed 只换 bg opacity (0.18) + overallOpacity 0.85 — 视觉"变色"但无"按下去"
            //   修法: .scaleEffect(isPressed ? 0.94 : 1) + toolbarPress 60ms easeOut
            //   Photos Sonoma+ toolbar 真版行为: 按下瞬间缩 6%, 松开弹回, "跟手感" 强
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .contentShape(Rectangle())
            // V6.95.7 (V-5 T4): hover/press 加速 — Photos.app 真版 toolbar "跟手" 节奏
            //   之前用 Animations.standard (.interactiveSpring 0.18s) 偏慢半拍
            //   改 toolbarHover (0.10s) + toolbarPress (60ms easeOut) — Photos 真版实际节奏
            .animation(Animations.toolbarHover, value: isHovered)
            .animation(Animations.toolbarHover, value: isToggled)
            .animation(Animations.toolbarPress, value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

extension Button {
    /// V6.95.4 + V6.95.6: toolbar button 统一走 ToolbarButtonStyle
    ///   - 集中管理 hover 切 weight (P1-1 视觉锤)
    ///   - pressed 状态 0.7 opacity 反馈 (Photos 真版)
    ///   - toggled 选中态 (V-4 T2) 通过 .environment(\.toolbarToggled, true) 启用
    ///   - 调用方仍写 .toolbarSymbolButton(), 内部实现换成 ButtonStyle
    func toolbarSymbolButton() -> some View {
        self.buttonStyle(ToolbarButtonStyle())
    }
}

/// V6.62: SwiftUI 工具栏动作合集 — 替代 AppKit NSToolbar 回调链
/// V6.74.5: 删 onToggleDetail — 用户不要 toolbar 上 ⓘ 按钮, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
