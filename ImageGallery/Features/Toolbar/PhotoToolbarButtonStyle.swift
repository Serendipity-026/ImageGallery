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
        // macOS toolbar: resting transparent, hover/pressed neutral, toggled accent.
        // Keep the chrome quiet so Button and Menu toolbar items read as one system family.
        let isActivated = isEnabled && (configuration.isPressed || isToggled || isHovered)
        let bgOpacity: Double = {
            guard isEnabled else { return 0.0 }
            if configuration.isPressed { return 0.12 }
            if isToggled { return 0.16 }
            if isHovered { return 0.08 }
            return 0.0
        }()
        let overallOpacity: Double = {
            if !isEnabled { return 0.4 }
            if configuration.isPressed { return 0.88 }
            return 1.0
        }()
        let isDestructive = configuration.role == .destructive
        let idleColor: Color = isDestructive ? .red : .primary
        return configuration.label
            .labelStyle(.iconOnly)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActivated ? Color.accentColor : idleColor)
            .font(.system(size: ToolbarIconStyle.size, weight: isToggled ? .medium : ToolbarIconStyle.weight))
            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill((isToggled ? Color.accentColor : Color.primary).opacity(bgOpacity))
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
            // Keep press feedback subtle; macOS toolbar controls should not jump.
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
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

// V6.166.34.3 (P0 extension 泛化, 2026-07-07): extension Button → extension View
//   之前: `extension Button` — 只对 Button<Label> 生效
//     用户 Xcode ⌘B 报 "PhotoToolbarView.swift:129:14 Value of type 'some View' has no member 'toolbarSymbolButton'"
//     真因: SwiftUI ToolbarItem closure 内 Button { } label: { Label } 在 @ToolbarContentBuilder
//           上下文里被 type-erase 成 `some View`, 编译器找 Button extension 失败
//         (L162/L172/L183 同样 ToolbarItem closure 上下文, 都潜在同样错)
//   修: 改 `extension View` — 所有 SwiftUI View 都能调 .toolbarSymbolButton()
//     内部 if let button = self as? Button<Label> type cast, Button 走 buttonStyle, 其他 noop
//     SwiftUI `.buttonStyle()` 强类型要求 Button 上下文, 用 type cast 隔离 compile-time 错
//   行为兼容: 所有调用方都能找到 method, Button 视觉不变
//     - Button { } label: { } 调用方: cast 成功, 走 buttonStyle(ToolbarButtonStyle()), 跟之前完全一致
//     - Menu/Toggle 等非 Button 调用方: cast 失败, 返回 self, 视觉等价于不调用
//   SwiftUI `Button` 是 generic struct Button<Label>, cast 需要 fully-qualified 形式
extension View {
    /// V6.95.4 + V6.95.6: toolbar button 统一走 ToolbarButtonStyle
    ///   - 集中管理 hover 切 weight (P1-1 视觉锤)
    ///   - pressed 状态 0.7 opacity 反馈 (Photos 真版)
    ///   - toggled 选中态 (V-4 T2) 通过 .environment(\.toolbarToggled, true) 启用
    ///   - 调用方仍写 .toolbarSymbolButton(), 内部实现换成 ButtonStyle
    ///   V6.166.34.3: 泛化到 View, Button 走 buttonStyle, 其他 noop
    @ViewBuilder func toolbarSymbolButton() -> some View {
        // SwiftUI `.buttonStyle()` 本身是 `extension View`, 任何 View 都能调
        //   SwiftUI runtime 在非 Button 上静默 noop, 不报 warning
        //   Button 调用方: 应用 ToolbarButtonStyle, 走 hover/pressed/toggled 视觉分支
        //   非 Button 调用方 (Menu/Toggle 等): noop, 视觉等价于不调用
        // 之前 `extension Button` 报错的真因: Swift 6 strict mode + ToolbarItem @ToolbarContentBuilder
        //   closure 内 Button 推断成 `some View` (type-erase), extension Button 找不到
        //   改 `extension View` 后, 任何 context 都能 dispatch, 解决问题
        self.buttonStyle(ToolbarButtonStyle())
    }

    func toolbarMenuButton(toggled: Bool = false) -> some View {
        modifier(ToolbarMenuButtonChrome(isToggled: toggled))
    }
}

private struct ToolbarMenuButtonChrome: ViewModifier {
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    let isToggled: Bool

    func body(content: Content) -> some View {
        let backgroundOpacity: Double = {
            guard isEnabled else { return 0.0 }
            if isToggled { return 0.16 }
            if isHovered { return 0.08 }
            return 0.0
        }()
        let foreground: Color = isToggled || isHovered ? .accentColor : .primary

        content
            .labelStyle(.iconOnly)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(foreground)
            .font(.system(size: ToolbarIconStyle.size, weight: isToggled ? .medium : ToolbarIconStyle.weight))
            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill((isToggled ? Color.accentColor : Color.primary).opacity(backgroundOpacity))
            )
            .grayscale(isEnabled ? 0.0 : 0.8)
            .opacity(isEnabled ? 1.0 : 0.4)
            .contentShape(Rectangle())
            .animation(Animations.toolbarHover, value: isHovered)
            .animation(Animations.toolbarHover, value: isToggled)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

/// V6.62: SwiftUI 工具栏动作合集 — 替代 AppKit NSToolbar 回调链
/// V6.74.5: 删 onToggleDetail — 用户不要 toolbar 上 ⓘ 按钮, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
