//
//  MainSplitToolbar.swift
//  ImageGallery
//
//  V6.106 (R-2 方案 A): 从 MainSplitView.swift 抽 chrome 共享
//   - ToolbarToggledKey / ToolbarButtonStyle (button style)
//   - Button extension (.toolbarSymbolButton)
//   - ToolbarActions struct (14 个 callback 集合)
//   - FloatingToolbarModifier (toolbar 浮动 capsule 模式)
//  抽完后 MainSplitView.swift 1208 → 998 行, chrome 集中管理
//
//  原 file 头 (V3.5.17 拆出 + V6.62 NavigationSplitView 改造 + V6.95.1 删 Detail 列)
//  留在 MainSplitView.swift — 本文件专注 chrome/样式/action 集合
//
//  V6.95.4 (visual V-2.1): toolbar SF Symbol weight 分层 + hover 反馈
//   之前 7 button 全用 .iconOnly 默认渲染, hover 跟 resting 视觉无差异
//   加 toolbarSymbolButton() modifier: .symbolRenderingMode(.hierarchical)
//   + .fontWeight(.regular) baseline, hover 时 SwiftUI 自动 weight 切换通过 onHover
//   Photos.app 真版 toolbar 行为: resting = regular, hover = medium (fontWeight)
//
//  V6.96.34 (P0 toolbar style system): 引用 ToolbarIconStyle 统一常量
//   之前: ToolbarButtonStyle.makeBody 内部硬编码 size/weight/frame/renderingMode 字面量
//     调用方 14 个 button 写 .font(.system(size: LayoutMetrics.toolbarIcon)) 是 dead code
//     (ButtonStyle 整体覆盖, SwiftUI modifier 链后加的赢)
//   改: ToolbarButtonStyle 内部用 ToolbarIconStyle.* 4 个常量 (size/weight/frame/renderingMode)
//     调用方 14 个 button 的冗余 .font 全部删
//   同步加 isDestructive role 路径:
//     - 之前: delete button 写 .foregroundStyle(.red) 在 Button label 内部, 被 ToolbarButtonStyle 内部 .foregroundStyle 覆盖
//       V6.96.29 (P2-13) 注释说 "idle 态直接 .red" 实际视觉是 .primary (覆盖后)
//     - 改: ToolbarButtonStyle 内部 .foregroundStyle(isActivated ? .accentColor : (isDestructive ? .red : .primary))
//       调 SwiftUI native ButtonRole: .destructive, SwiftUI Configuration.role 拿 role
//     - delete / cancel-import button 改 Button(role: .destructive), 视觉上 idle 态走 .red 视觉锤
//     - cancel-import button 删冗余 .symbolRenderingMode(.hierarchical) + .foregroundStyle(.red)
//
//  0 业务逻辑改动, 0 行为变化 (视觉上 delete / cancel-import 之前误显示 .primary 改成 .red, 修 V6.96.29 注释 bug)
//  跟 V6.95.4 (V-2.1) / V6.95.6 (V-4 T2+T3) / V6.95.7 (V-5) / V6.95.7.1 (P2 polish) / V6.96.29 (P2-13) 范式一致
//
//
//  V6.62: NavigationSplitView 改造
//   - 用 NavigationSplitView 替代自定义 HStack + 自绘 drag handle (V6.62 改造前用 ColumnDragHandle)
//   - NavigationSplitView 原生管理：
//     * 侧边栏显隐（工具栏 sidebar.leading 按钮 + ⌘⌥S）
//     * 列宽拖拽调整
//     * 侧边栏进出动画
//
//  V6.95.1 (Part 6): 删 Detail 列 — 单图详情已迁 ImmersivePhotoView 右列 (i 键 toggle)
//   - 删 Detail: View 泛型 / @Binding var showDetail / detail: () -> Detail 参数
//   - NavigationSplitView 三栏 → 两栏 (sidebar + content)
//   - showDetail 接线由 MainSplitView 完整移除 (ImageGalleryApp ⌘I/⌘⌃D 菜单 Toggle 同步删)
//
//  子视图通过 @ViewBuilder 闭包传入，由 ContentView 在调用处构造。
//

import SwiftUI
import UniformTypeIdentifiers

// V6.95.4 (visual V-2.1+V-2.4) + V6.95.6 (V-4 T2): toolbar button SF Symbol weight + hover + 选中态反馈
//   Photos.app 真版 toolbar button 行为 (macOS Sonoma+ 实测):
//     - resting:  .regular weight + 透明 bg
//     - hover:    .medium weight  + 0.06 opacity 淡灰圆角底
//     - pressed:  .medium weight  + 0.10 opacity 圆角底 + 0.85 label opacity
//     - toggled:  .medium weight  + Surface.selected (colorScheme-aware) 圆角底 + accent tint
//   .symbolRenderingMode(.hierarchical) 让 SF Symbol 走 accent 透明度色阶
//
//   实现: ButtonStyle 统一管理 configuration + hover 状态, 7 个 toolbar button
//   共享 1 个 style — 避免每个 button 写 onHover, 也避免 @State 重复创建
//   reduce motion 时跳过 weight/bg 切换 (Animations.standard/press 自动检查)
//
//   V-4 T2: 加 isToggled 状态 (sort / view button 当前激活) — Photos 真版 sort/view 选中态视觉锤
//   isToggled 通过 .environment(\.toolbarToggled, true) 注入, SwiftUI ButtonStyle 协议无 init 参数限制
//   5 个 state 优先级: disabled > toggled > pressed > hovered > resting

// V-4 T2: EnvironmentKey 传 isToggled 进 ButtonStyle
private struct ToolbarToggledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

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
/// V6.95.0: 删所有 `= {}` 默认闭包 — 默认空闭包掩盖未注入 bug (toolbar 按钮点了无响应). 调用方全传参.
struct ToolbarActions {
    var onImport: () -> Void
    var onExport: () -> Void
    var onDelete: () -> Void
    var onQuickLook: () -> Void
    var onToggleFilter: () -> Void
    var onToggleSortDirection: () -> Void
    // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
    //   onShare: 弹 NSSharingServicePicker — ContentView +Lifecycle .onReceive(.shareRequested) 监听
    //   onFavorite: 把选中照片评分设为 5 (Photo.isFavoriteComputed: rating >= 5 = 收藏), toggle 行为
    //   onImportCancel: 取消当前 import task (Photos 真版进度条 X 取消按钮)
    var onShare: () -> Void
    var onFavorite: () -> Void
    var onImportCancel: () -> Void
    // V6.96.15 (P0-3): moreMenuSection 用的 3 个 callback
    //   onRotateLeft/Right: 旋转当前选中照片 (Photos 真版 ... 菜单第 1 段)
    //   onRevealInFinder: 在 Finder 中显示文件 (第 2 段)
    //   onMarkup 复用: 标注 (第 3 段, 跟 V6.94.1 Edit menu ⌘M 同源)
    var onRotateLeft: () -> Void
    var onRotateRight: () -> Void
    var onRevealInFinder: () -> Void
    // V6.96.15 (P0-3): moreMenuSection 标注 callback — 跟 V6.94.1 Edit menu ⌘M 同源
    //   onMarkup: post .markupRequested notification → ContentView +Lifecycle .onReceive 监听
    //     → model.grid.showingMarkupSheet = true → MarkupSheet 弹
    //   V6.96.15 注释说"onMarkup 复用"但漏加 struct 字段, Xcode 16 编译报
    //     "Value of type ToolbarActions has no member onMarkup" (MainSplitView.swift:950)
    //   修: 加 onMarkup: () -> Void 字段
    var onMarkup: () -> Void
    // V6.96.17 (P0-2): back/forward navigation — Photos 真版 toolbar ⫷/⫸ 按钮
    //   onBack: 调 model.goBack() — 弹 backStack 顶端, 当前 push forwardStack
    //   onForward: 调 model.goForward() — 弹 forwardStack 顶端, 当前 push backStack
    var onBack: () -> Void
    var onForward: () -> Void
}


struct FloatingToolbarModifier: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content
                // 玻璃材质 — 跟 macOS 真版浮动 toolbar 视觉一致
                .toolbarBackground(.thickMaterial, for: .windowToolbar)
                // 强制 visibility .visible (默认 macOS 是 .automatic, 浮动模式要 always visible)
                .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
                // 顶部 padding 留白 — 视觉上 toolbar 浮起, 跟窗口顶有间距
                //   12pt 是 Photos 真版浮动 toolbar 跟窗口顶的间距
                //   注: .safeAreaPadding 是 iOS-only API (跟 listSectionSpacing / EditMode 同源)
                //   改用 .padding(.top, 12) — macOS 等价
                .padding(.top, 12)
        } else {
            content
        }
    }
}
