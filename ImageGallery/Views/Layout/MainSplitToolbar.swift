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
