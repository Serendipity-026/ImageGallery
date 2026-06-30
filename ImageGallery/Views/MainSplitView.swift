//
//  MainSplitView.swift
//  ImageGallery
//
//  两列布局：侧栏 / 内容。
//  V3.5.17：从 ContentView.swift 拆出。
//
//  V6.95.4 (visual V-2.1): toolbar SF Symbol weight 分层 + hover 反馈
//   之前 7 button 全用 .iconOnly 默认渲染, hover 跟 resting 视觉无差异
//   加 toolbarSymbolButton() modifier: .symbolRenderingMode(.hierarchical)
//   + .fontWeight(.regular) baseline, hover 时 SwiftUI 自动 weight 切换通过 onHover
//   Photos.app 真版 toolbar 行为: resting = regular, hover = medium (fontWeight)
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
        return configuration.label
            .labelStyle(.iconOnly)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(isActivated ? Color.accentColor : .primary)
            .font(.system(size: LayoutMetrics.toolbarIcon, weight: (isHovered || isToggled) ? .medium : .regular))
            .frame(width: LayoutMetrics.toolbarFrame, height: LayoutMetrics.toolbarFrame)
            // V6.95.7 (V-5 打磨): SF Symbol 切换 bounce — macOS Sonoma+ 真版特性
            //   排序/视图切换 mode 时 symbol 弹一下 (Apple 文档 symbolEffect API)
            //   之前没弹, 视觉切换"静默" — 缺 Photos 真版 micro-interaction
            //   .bounce 持续 ~0.4s, isToggled 变化时触发, 视觉锤强且不喧宾夺主
            .symbolEffect(.bounce.down, value: isToggled)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Color.accentColor.opacity(bgOpacity))
            )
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

struct MainSplitView<Sidebar: View, Center: View>: View {
    /// V6.62: SwiftUI 工具栏动作
    let toolbarActions: ToolbarActions
    
    @Binding var searchText: String
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var thumbnailSize: Double
    @Binding var filterState: FilterState
    @Binding var selectionEmpty: Bool
    @Binding var selectionSingle: Bool
    // V6.96.17 (P0-2): navigation history canGoBack/canGoForward
    //   toolbar back/forward button 的 disabled 状态
    //   ContentView 注入 model.backStack.isEmpty / model.forwardStack.isEmpty
    //   bool binding 跟其他 selectionEmpty/selectionSingle 同模式
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var importProgress: Double
    @Binding var recentSearches: [String]
    // V6.74.4: onSearchSubmit 闭包 — 用户回车时调, ContentView 注入 { model.grid.recordRecentSearch($0) }
    let onSearchSubmit: (String) -> Void
    let allFolders: [Folder]
    let allTags: [Tag]
    // V6.95.17 (V-5 hotfix 收尾): 删 floatingToolbar init 参数
    //   之前 V6.95.12 加 init 参数 + V6.95.16.2~9 连续 8 个 hotfix 都修不好
    //   改: MainSplitView 内部用 @AppStorage 直接读 UserDefaults (跟其他 .floating toolbar 联动方式一致)
    //   ContentView 不传参数, 完全解耦, 避免 init 调用链再翻车
    //   SettingsView 切 toggle → UserDefaults 写入 → @AppStorage 响应 → MainSplitView.floatingToolbar 自动更新
    // V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — false 系统默认, true 玻璃浮岛
    @AppStorage(UserDefaultsKeys.floatingToolbar) private var floatingToolbar: Bool = false
    // V6.96.15 (P0-1): sidebar 显隐 — @AppStorage 直接读 UserDefaults
    //   跟 @AppStorage(UserDefaultsKeys.floatingToolbar) 同 pattern
    //   跟 ContentView 的 Bindable(model.settings).showSidebar 共享同一 UserDefaults key
    //   ContentView 改 settings.showSidebar → UserDefaults 写入 → 这里响应 → toolbar button 状态同步
    @AppStorage(UserDefaultsKeys.showSidebar) private var showSidebar: Bool = true
    // V6.96.15 (P0-1): NavigationSplitView 双向 column visibility
    //   @AppStorage 不能直接作 NavigationSplitView(columnVisibility:) 参数 (需要 Binding<NavigationSplitViewVisibility>)
    //   @State 走 .onChange 跟 @AppStorage 双向同步
    //   改 showSidebar (toolbar button) → @State 改 → NavigationSplitView 自动收起
    //   NavigationSplitView 内部改 (用户拖动关闭) → @State 改 → @AppStorage 同步写回
    @State private var sidebarColumnVisibility: NavigationSplitViewVisibility = .all
    // V6.96.28 (P2-12 polish): navTick — 跟踪 back/forward navigate 次数
    //   back/forward 无稳定 trigger source (canGoBack 切 false→true→false 反复)
    //   改: 每次 onBack/onForward 触发时 navTick += 1, symbolEffect value 用 navTick
    //     navigate 动作 → bounce 视觉锤
    @State private var navTick: Int = 0
    // V6.96.31 (P2-15 polish): favTick — 跟踪 favorite toggle 次数
    //   favorite button 有 toggle 语义 (心形 outline ↔ fill), 但 V6.96.10 toolbar 极简不画 fill
    //   改: 用 favTick 累加作为 symbolEffect trigger, 跟 navTick 同模式
    //   分享 button 1-shot action, 走 .nonRepeating 首次 bounce (V6.96.26 同模式)
    @State private var favTick: Int = 0
    // V6.96.32 (P2-16 polish): importTick — 跟踪 importProgress 0/非0 边界次数
    //   importProgress 0→>0 (导入开始) / >0→0 (导入完成) 触发 tick += 1
    //   双 Button (.nonRepeating) bounce 视觉锤 — 开始/完成都给用户即时反馈
    //   跟 navTick / favTick 同模式
    @State private var importTick: Int = 0
    @State private var showingFilter = false
    // V6.95.3 (visual V-1.1): colorScheme 注入 — popover row 选中态走 Surface.selected(for:)
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingSortPopover = false
    // V6.96.18 (P1-5): 删 showingViewPopover @State — view 改 segmented Picker 后 0 引用
    //   之前 view button 走 popover,需要 @State 控制 popover 显隐
    //   现在 Picker 直接绑 $viewMode binding,不需要中间 state
    @Binding var isDropTargeted: Bool
    @Binding var isBoxSelecting: Bool

    let onDrop: ([NSItemProvider]) -> Bool
    let sidebar: Sidebar
    let center: Center

    init(
        isDropTargeted: Binding<Bool>,
        isBoxSelecting: Binding<Bool>,
        onDrop: @escaping ([NSItemProvider]) -> Bool,
        toolbarActions: ToolbarActions,
        searchText: Binding<String> = .constant(""),
        sortOption: Binding<SortOption> = .constant(.importedAtDesc),
        viewMode: Binding<ViewMode> = .constant(.grid),
        thumbnailSize: Binding<Double> = .constant(200),
        filterState: Binding<FilterState> = .constant(.empty),
        selectionEmpty: Binding<Bool> = .constant(true),
        selectionSingle: Binding<Bool> = .constant(false),
        // V6.96.17 (P0-2): navigation history 默认 false (Preview 场景)
        canGoBack: Binding<Bool> = .constant(false),
        canGoForward: Binding<Bool> = .constant(false),
        importProgress: Binding<Double> = .constant(0),
        recentSearches: Binding<[String]> = .constant([]),
        onSearchSubmit: @escaping (String) -> Void = { _ in },
        allFolders: [Folder] = [],
        allTags: [Tag] = [],
        // V6.95.17: 删 floatingToolbar init 参数 (改 @AppStorage 内部读)
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder center: () -> Center
    ) {
        self.toolbarActions = toolbarActions
        self._searchText = searchText
        self._sortOption = sortOption
        self._viewMode = viewMode
        self._thumbnailSize = thumbnailSize
        self._filterState = filterState
        self._selectionEmpty = selectionEmpty
        self._selectionSingle = selectionSingle
        self._canGoBack = canGoBack
        self._canGoForward = canGoForward
        self._importProgress = importProgress
        self._recentSearches = recentSearches
        self.onSearchSubmit = onSearchSubmit
        self.allFolders = allFolders
        self.allTags = allTags
        // V6.95.17: 删 self.floatingToolbar = floatingToolbar (改 @AppStorage 内部读)
        self._isDropTargeted = isDropTargeted
        self._isBoxSelecting = isBoxSelecting
        self.onDrop = onDrop
        self.sidebar = sidebar()
        self.center = center()
    }

    // V6.95.6 (V-4 T1): toolbar 物理分段 — Photos.app 真版 macOS toolbar 结构
    //   V6.96.7 最终态: 段间用 visible 1pt × 18pt Divider 切分 (3 段视觉边界)
    //     段 1 (selection)   .automatic        — 导出/删除/预览 (左 cluster)
    //     段 1.5 (separator) .automatic        — 1pt × 18pt Divider (segment separator)
    //     段 2 (zoom)       .automatic        — [-] [+] 缩略图 stepper (中左 cluster)
    //     段 2.5 (separator) .automatic        — 1pt × 18pt Divider (segment separator)
    //     段 3 (filter)     .automatic        — 筛选/排序/视图 (中 cluster,3 button 紧贴)
    //     段 4 (progress)   .secondaryAction  — 导入进度条 (cond)
    //     段 5 (import)     .primaryAction    — 导入 (最右 cluster)
    //
    //   视觉顺序: [selection] | [zoom] | [filter] [progress] [import]
    //                            segment sep  segment sep
    //   selection/zoom/filter 都在 .automatic cluster,但用 visible Divider 强制段间边界
    //   段内 8pt SwiftUI native gap,段间 8pt + 1pt Divider + 8pt = 17pt
    //   跟 macOS 真版 Photos toolbar segment separator 视觉一致
    //   Photos 真版: [share] [edit] | [view options] | [import] — 也是用 visible separator
    //
    //   V6.96.7 调整: 段间从不可见 Spacer → visible 1pt × 18pt Divider
    //     之前 V6.96.6: filter 跟 zoom 都 .automatic,中间 8pt native gap,视觉"挤成一团"
    //     改: 段间插 visible Divider (1pt × 18pt,tertiary 35%) — Photos 真版 segment separator
    //     segment sep 让 selection / zoom / filter 3 段视觉清晰分组
    //     快捷键 0 改,数据 binding 0 改

    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        // V6.96.15 (P0-1): sidebar toggle button — Photos 真版 toolbar 最左
        //   Photos 真版: toolbar 第 1 个 button 是 sidebar.leading 图标,点 toggle 侧栏显隐
        //   我们之前: 只有 ⌘\ 快捷键 + View 菜单 Toggle,toolbar 上看不到 sidebar button
        //   修: 加 placement: .navigation 的 sidebar toggle button — 视觉一眼能找到
        //   SwiftUI 限制: macOS toolbar .navigation 位置在 .automatic 之前,系统自动跟 NSToolbar 联动
        //   系统级 toggle (跟 NavigationSplitView 自己管理的列宽一致) — 不用我们管 binding
        //   icon: sidebar.leading (跟 macOS 真版 Sonoma+ 完全一致)
        //   shortcut hint: "显示/隐藏边栏 (⌘\\)" 跟 menu 同步
        // V6.96.15 (P0-1): 用 SwiftUI @AppStorage 直接读 UserDefaults 跟 View 菜单 Toggle 同步
        //   MainSplitView 没接 settings binding,直接 @AppStorage("showSidebar") 是最简单方案
        //   ContentView 把 SharedSettings 注入 environment,这里读 UserDefaults 跟 menu 同步
        //   未来如果引入全局 @Environment UserSettings,可改成更优雅的注入方式
        ToolbarItem(placement: .navigation) {
            Button {
                showSidebar.toggle()
            } label: {
                // V6.96.27 (P2-11 polish): sidebar toggle button 加 .symbolEffect(.bounce) 反馈
                //   之前 V6.96.15 (P0-1): sidebar toggle button 点击 toggle showSidebar, 0 视觉锤
                //     NavigationSplitView 自身有 slide 动画 (0.3s), 但 toolbar button 0 反馈
                //   Photos 真版 (macOS Sonoma+) sidebar toggle: 按钮 icon 不 bounce
                //     但 Photos 真版侧栏 slide 时 toolbar 区域有微妙 column 变化提示
                //   改: 加 .symbolEffect(.bounce.down, value: showSidebar)
                //     showSidebar 变化触发 bounce — 视觉锤强化"侧栏已切换"
                //     跟 V6.96.23 filter / V6.96.24 sort / V6.96.25 view mode 同模式 (P2 polish 4 段统一)
                //   性能: 0 开销 (showSidebar binding 变化时触发, 单次 bounce)
                Label("边栏", systemImage: "sidebar.leading")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: showSidebar)
            }
            .toolbarSymbolButton()
            .help(showSidebar ? "隐藏边栏 (⌘\\)" : "显示边栏 (⌘\\)")
            .accessibilityLabel("边栏")
            // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
            .accessibilityHint(showSidebar ? "隐藏 sidebar" : "显示 sidebar")
            .focusable()
            .focusEffectDisabled(false)
        }
        // V6.96.17 (P0-2): back/forward buttons — Photos 真版 toolbar 左起第 1-2 个
        //   Photos 真版: sidebar toggle 右是 ⫷/⫸ 双按钮, 走 sidebar section 浏览历史
        //   之前: 完全没实现, 用户切 sidebar section 后无法回退
        //   修: 加 back/forward 2 button, 走 ContentViewModel.backStack/forwardStack
        //   backStack 空时 back disabled, forwardStack 空时 forward disabled
        //   icon: chevron.backward / chevron.forward (跟 Photos 真版 macOS 14+ 一致)
        //   快捷键: ⌘[ / ⌘] 跟 Safari/Finder 标准 back/forward 一致
        //   behavior: 通过闭包注入到 MainSplitView, MainSplitView 调 toolbarActions.onBack/onForward
        ToolbarItem(placement: .navigation) {
            Button {
                toolbarActions.onBack()
                // V6.96.28: back 触发 navTick +1 — 视觉锤 feedback
                navTick &+= 1
            } label: {
                // V6.96.28 (P2-12 polish): back button 加 .symbolEffect(.bounce.right) 反馈
                //   chevron.backward (后退) 视觉方向 ←, bounce 跟方向同向 .bounce.right
                //   value: navTick — navigate 动作触发 bounce
                //   跟 V6.96.23/24/25/26/27 同模式 (P2 polish 5 段统一)
                Label("后退", systemImage: "chevron.backward")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: navTick)
            }
            .toolbarSymbolButton()
            .disabled(!canGoBack)
            .help("后退 (⌘[)")
            .accessibilityLabel("后退")
            // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
            .accessibilityHint("返回上一个 sidebar section")
            .focusable()
            .focusEffectDisabled(false)
        }
        ToolbarItem(placement: .navigation) {
            Button {
                toolbarActions.onForward()
                // V6.96.28: forward 触发 navTick +1 — 视觉锤 feedback
                navTick &+= 1
            } label: {
                // V6.96.28: forward button 加 .symbolEffect(.bounce.left) 反馈
                //   chevron.forward (前进) 视觉方向 →, bounce 跟方向反向 .bounce.left
                //   (前进 bounce 往左, 因为按钮 bounce 方向=弹回原位)
                //   value: navTick — 跟 back 共享 trigger
                Label("前进", systemImage: "chevron.forward")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: navTick)
            }
            .toolbarSymbolButton()
            .disabled(!canGoForward)
            .help("前进 (⌘])")
            .accessibilityLabel("前进")
            // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
            .accessibilityHint("前进到下一个 sidebar section")
            .focusable()
            .focusEffectDisabled(false)
        }
        // V6.95.53 (P4 dead code 清理): 删 V-7 P3 重复 modifier (L412-413 之前)
        //   重复 .help("前进 (⌘])") + .accessibilityLabel("前进") — 后者覆盖前者, 前面 2 行变 dead
        //   保留 L407-408 (改前) + L410-411 (V-7 新增 hint + focusable)
        // V6.96.20 (P2-4 polish): navigation (back/forward) → selection 段间 visible separator
        //   之前 V6.96.7: 只在 selection↔zoom / zoom↔filter 插了 1pt×18pt Divider
        //     navigation 段 (sidebar toggle / back / forward) 跟 selection 段视觉连续
        //     用户难分辨 "我看到的是 navigation 还是 selection"
        //   改: 在 forward button 后面, selection 段前面插 visible 1pt×18pt Divider
        //     跟 V6.96.7 既有 separator 同款 (.tertiary 0.35 opacity)
        //     视觉: [sidebar] [back] [forward] | [selection 3 btn] | [zoom] | [filter 4 btn] [more] | [import]
        //     5 段视觉边界 (前 2 段) — 跟 Photos 真版 5 段 toolbar 范式完全对齐
        //   性能: 1 frame 0 开销 (仅插入 1 个 ToolbarItem)
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        // V6.95.53.10 (P5+1 hotfix #10): wrap 9 剩余 items 在 Group { } — SwiftUI ToolbarContentBuilder.buildBlock 限制
        //   toolbarContent body 之前 13 顶层 items (3 nav + 1 div + 4 div + 5 section) 超 buildBlock overload 上限 (C0...C9 = 10 args)
        //   Swift 6.3 编译器报告误导错 "Extra arguments at positions #11, #12, #13 in call" 指第 1 个 ToolbarItem (line 345)
        //   实际 buildBlock 没 11/12/13 args overload, 不能合并; 真根因是 body items 超 10
        //   修: 用 Group { } 嵌套剩余 9 items, 顶层 buildBlock 只看到 5 items (3 nav + 1 div + 1 Group)
        //   Group<some ToolbarContent> 仍 conform ToolbarContent, buildBlock 1 arg overload 接收
        //   行为 0 改: Group 对 SwiftUI toolbar 是透明的, 渲染顺序、segment separator、bounce effect 全保留
        Group {
        selectionSection()
        // V6.96.7: 在 selection 跟 zoom 中间插 visible 1pt × 18pt Divider (系统级 segment separator)
        //   之前 V6.96.5 用 16pt Color.clear spacer 强制切段,但所有 .automatic 段视觉上还是"1 大组"
        //   SwiftUI macOS 限制: 同 placement 的 ToolbarItem 视觉上连续,8pt native gap 不够"段感"
        //   改: visible Divider 1pt × 18pt (跟 macOS 真版 toolbar segment separator 视觉一致)
        //   段间 8pt + Divider 1pt + 8pt = 17pt 视觉距离 (segment separator 标准)
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        // V6.96.4: zoom 段移到 filter 段前面 — 视觉顺序: 选择 (左) → 缩放 (中左) → 视图 (中) → 导入 (右)
        // V6.96.7: 在 zoom 跟 filter 中间也插 visible 1pt × 18pt Divider (跟 selection ↔ zoom 一致)
        //   视觉: [selection]  |  [zoom]  |  [filter]  [import]
        //              ^^^        ^^^         ^^^
        //         segment sep  segment sep  cluster (3 btn native 8pt gap)
        layoutSection()
        // V6.96.7: zoom 跟 filter 中间 visible Divider
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        filterSection()
        // V6.96.15 (P0-3): moreMenuSection — Photos 真版 toolbar 最右 ... 菜单
        //   Photos 真版: toolbar 末尾有 ellipsis.circle Menu button,装未暴露的操作
        //   我们这里: 4 个操作 — 旋转/在 Finder 中显示/标注/添加标签
        //   视觉: Menu button 用 systemImage: "ellipsis.circle",点击展开 menu
        //   行为: 走 ToolbarActions.onRevealInFinder / onRotateLeft / onRotateRight
        //         + onMarkup 复用 (跟 V6.94.1 P0 #3 同源)
        // V6.96.20 (P2-4 polish): filter → more menu 段间 visible separator
        //   之前 V6.96.7: filter 段 (筛选/排序/视图) 跟 moreMenu 段 (旋转/显示/标注) 视觉连续
        //     filter 是 "view options" — 改视图本身
        //     more menu 是 "selection actions" — 改选中照片
        //     语义上 2 类操作, 视觉上 1 大组, 跟 Photos 真版 toolbar "5 段视觉边界" 范式不符
        //   改: 在 filter 段后面, moreMenu 段前面插 visible 1pt×18pt Divider
        //     跟 V6.96.7 既有 separator 同款 (.tertiary 0.35 opacity)
        //     视觉: [filter 4 btn] | [more menu] — view options 段 / selection actions 段 边界清晰
        //   性能: 1 frame 0 开销
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        //   selectionEmpty 时 disabled — 跟其他 selection 段 button 一致
        moreMenuSection()
        // V6.95.16.14: progressSection 放在 filterSection 跟 importSection 之间
        progressSection()
        importSection()
        } // Group { } — 9 剩余 items 嵌套
    }

    // V-4 T1 段 1: 选择操作 (.automatic) — 导出/删除/预览
    @ToolbarContentBuilder
    private func selectionSection() -> some ToolbarContent {
        // V6.96.14 (bug fix): 撤销 V6.96.9 (P0-1) "selectionEmpty 时整段消失" 改造
        //   之前 V6.96.9: 整段 if !selectionEmpty { ... } 包裹, 未选时 toolbar 看不到快速查看/删除
        //   bug: 用户启动 app 看到 toolbar 极简, 找不到"快速查看"和"删除"功能
        //     selectionEmpty 是默认状态 — 用户没意识到要选中照片才能看到 button
        //     macOS Photos 选中的语义隐式, 用户首次用"以为按钮没了"反馈强烈
        //   Photos 真版是"整段消失", 但 Photos 用户习惯先选中后操作, 流失影响小
        //   我们 app 用户多 workflow = 选中 → 立刻操作, 但 button 消失是 UX 断层
        //   修: 改回 V6.95 范式 — 3 button 始终可见, selectionEmpty 时 disabled 灰化
        //     - ToolbarButtonStyle (L66-141) 已支持 disabled 视觉 (0.4 opacity + 0 bg)
        //     - 启动 toolbar 看到完整 7 button, 选中后变可点 — 视觉一致, "功能永远在那"
        //     - 跟 Finder 真版 toolbar 范式一致 (Finder trash button 永远可见, 无选时灰)
        //     - 视觉对比: 之前 (启动极简/选中出现) vs 现在 (启动全显/灰化)
        //   行为保留:
        //     - 快捷键 ⌘E/⌫/Space 仍走 onExport/onDelete/onQuickLook, 0 冲突
        //     - 预览 button 仍 .disabled(!selectionSingle) — 多选时不能 QuickLook
        //     - 导出/删除 button .disabled(selectionEmpty) — 必须有选中
        ToolbarItem(placement: .automatic) {
            // 2026-06-29 P0-B2: 3 button 合并单 ToolbarItemGroup, 内 HStack spacing 4pt
            //   之前: 3 个独立 ToolbarItemGroup(.automatic), SwiftUI 自动加 segment gap (~8pt), 视觉"散"
            //   修后: 单 group + HStack 4pt 间距, 7 button 视觉紧凑 — Photos 真版 toolbar 范式
            // V6.96.11 (P1-2 polish): 4pt → 6pt (呼吸感)
            //   4pt 在 28pt button frame 下太贴,密集感强 — 3 button 一组视觉上"挤"
            //   Photos 真版: 28pt button 之间 6-8pt 是 "cluster 内" 标准间距
            //   6pt = 28 * 0.21, 跟 Apple HIG "icon button 间距建议 0.2x 高度" 一致
            HStack(spacing: 6) {
                Button { toolbarActions.onExport() } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "导出选中照片")
                .accessibilityLabel("导出")
                Button { toolbarActions.onDelete() } label: {
                    // V6.96.29 (P2-13 polish): delete button 加 .foregroundStyle(.red) 视觉锤
                    //   之前: 删除 button 跟其他 button 同色 (跟 .toolbarSymbolButton 一致)
                    //     destructive 操作视觉上跟普通 action 一样, 用户点错风险高
                    //   Photos 真版 (macOS Sonoma+): trash button 在 idle 态是 secondary 色
                    //     hover 时切 .red 视觉锤 (destructive 红色提示)
                    //   我们的实现: idle 态直接 .red — 跟 V6.96.10 import cancel button 同款
                    //     import cancel 是"进行中取消"destructive, 这里 delete 是"删除"destructive
                    //     两类 destructive 操作统一红色, 视觉锤强
                    //   性能: 0 开销 (静态 foregroundStyle)
                    //   注: 不用 .symbolRenderingMode(.multicolor) — Photos 真版 trash icon 是 mono 红
                    Label("删除", systemImage: "trash")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                        .foregroundStyle(.red)
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "删除选中照片")
                .accessibilityLabel("删除")
                // V6.96.8 (P0-1): 预览 icon "eye" → "eye.fill"
                //   macOS QuickLook 真版用 eye.fill (fill = "已查看" 状态)
                //   outline 是 "未查看" — 用在 QuickLook 上下文语义错位
                // V6.96.14: 预览 button 改 selectionEmpty 时也 disabled (跟导出/删除同步)
                //   之前只 .disabled(!selectionSingle) — 0 选时 selectionSingle 是 false, 实际已经 disabled
                //   显式 .disabled(selectionEmpty || !selectionSingle) 让 disabled 条件一目了然
                Button { toolbarActions.onQuickLook() } label: {
                    Label("预览", systemImage: "eye.fill")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty || !selectionSingle)
                .help(selectionEmpty ? "请先选中照片" : !selectionSingle ? "只能预览单张照片" : "快速查看 (空格)")
                .accessibilityLabel("预览")
            }
        }
    }

    // V-4 T1 段 2: 视图控制 (.automatic) — 筛选/排序/视图
    //   V6.96.6: .principal → .automatic,让 zoom 跟 filter 视觉连续
    //     之前 .principal 强制中央居中,zoom 跟 filter 中间有大段空白
    //   视觉顺序: zoom → filter,中间靠 SwiftUI native 8pt gap 切分
    //   sort / view 用 .environment(\.toolbarToggled, ...) 走 T2 选中态视觉锤
    @ToolbarContentBuilder
    private func filterSection() -> some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
            Button { showingFilter.toggle() } label: {
                // V6.96.23 (P2-7 polish): filter icon 激活态切换 circle → circle.fill
                //   之前: filterState.isActive 用 .environment(.toolbarToggled) 高亮 background tint
                //     但 SF Symbol 本身一直是 .circle (空心) — 视觉锤不完整
                //     tint 高亮 + 空心 icon 视觉冲突, 跟 Photos 真版 filter 范式不符
                //   Photos 真版 (macOS Sonoma+): filter active 时 SF Symbol 切 .fill
                //     - line.3.horizontal.decrease.circle (idle) — 空心
                //     - line.3.horizontal.decrease.circle.fill (active) — 实心
                //     + 仍保留 badge 计数 (filterState.activeCount)
                //   改: 动态 SF Symbol 切换, .environment(.toolbarToggled) 跟 SF Symbol 同步
                //     idle + popover 关闭: 空心 circle
                //     active / popover 打开: 实心 circle.fill + 已有 badge
                //   性能: SF Symbol 切换是 0 开销 (SwiftUI Image system name 重渲染)
                Label("筛选", systemImage: filterState.isActive || showingFilter
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    // V6.96.23: SF Symbol 切换加 .symbolEffect(.bounce) — 视觉锤强化
                    //   filterState.isActive 变化触发 bounce, 用户感知"filter 已生效"
                    //   Photos 真版 (Sonoma+) filter 切换有 subtle bounce 反馈
                    .symbolEffect(.bounce.down, value: filterState.isActive)
            }
            .toolbarSymbolButton()
            // V6.96.9 (P0-5): filter button 在 filterState.isActive 时持续高亮 — Photos 真版 filter 视觉锤
            //   之前: 只在 popover 打开时高亮 (没显式 .environment 注入,所以默认不高亮)
            //   Photos 真版: filter 激活时 button 持续 tint (跟 .toggled 视觉一致)
            //   改: filterState.isActive 时 button tint,关闭 popover 后仍有视觉反馈
            //   badge (filterState.activeCount) 保持 V6.95.33 行为 — 红点 + 数字
            .environment(\.toolbarToggled, filterState.isActive || showingFilter)
            .help(filterState.isActive ? "筛选 · \(filterState.activeCount) 项已激活" : "筛选")
            .accessibilityLabel("筛选")
            .overlay(alignment: .topTrailing) {
                if filterState.isActive {
                    Text("\(filterState.activeCount)")
                        // V6.95.33 (polish P1-5 残部): 11pt badge → 12pt captionPlus
                        //   plan: "toolbar badge 11pt 偏小" — filter 激活计数快速浏览时 11pt 难读
                        //   Typography.badge = Font.caption2 (11pt), 改 Typography.captionPlus (12pt)
                        .font(Typography.captionPlus).foregroundStyle(.white)
                        .padding(Spacing.xs).background(Color.red).clipShape(Circle())
                        .offset(x: 8, y: -8)
                }
            }
            .popover(isPresented: $showingFilter) {
                FilterPanelView(filterState: $filterState, folders: allFolders, tags: allTags, onClose: { showingFilter = false })
            }
        }
        ToolbarItemGroup(placement: .automatic) {
            // V6.95.6 (V-4 T2): sort popover 打开时高亮 — Photos 真版 sort 选中态视觉锤
            //   .environment 必须在 .toolbarSymbolButton() 之前, 状态才能进 ButtonStyle
            // V6.95.6 (V-4 T2 修正): .environment 必须在 .toolbarSymbolButton() 之后
            //   .toolbarSymbolButton() 是 `extension Button` 上的方法, .environment 返回 some View
            //   SwiftUI modifier 链在 View tree 上组合, ButtonStyle 的 @Environment 仍能读
            //   跟 handoff 注释"必须在 Button 主体上注入"语义不同 — environment 是 tree propagation, 不是类型层面
            Button { showingSortPopover.toggle() } label: {
                // V6.96.24 (P2-8 polish): sort icon 加 .symbolEffect(.bounce) 反馈
                //   之前: sort button 走 .environment(.toolbarToggled, showingSortPopover) 高亮
                //     popover 打开/关闭时 button tint 切换, 但 SF Symbol 0 动画
                //   Photos 真版 (Sonoma+) sort 切换有 subtle bounce — 视觉锤强化
                //   跟 V6.96.23 filter icon bounce 保持同模式 (V-4 T2 一致性)
                //   value: showingSortPopover — popover 打开/关闭触发 bounce
                //   性能: symbolEffect 0 成本 (跟 filter 共享同一引擎)
                Label("排序", systemImage: sortOption.toolbarIcon)
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: showingSortPopover)
            }
            .toolbarSymbolButton()
            .environment(\.toolbarToggled, showingSortPopover)
            // V6.96.11 (P1-3 polish): sort button .help 加 ⇧⌘S 快捷键提示
            //   之前 V3.5.D: 只显示 "排序" — 用户不知道有 toggle direction 快捷键
            //   Photos 真版 toolbar button: hover 显示 "Sort (⇧⌘S)" — 快捷键 hint
            //   改: "排序 (⇧⌘S 切换方向)" — toolbar 点开 popover,⇧⌘S 切 asc↔desc
            //   自定义排序时 sortToggleRequested 是 no-op,help 仍然显示,无副作用
            .help("排序 (⇧⌘S 切换方向)")
            .accessibilityLabel("排序")
            .popover(isPresented: $showingSortPopover) {
                // V6.96.13 (bug fix): popover row icon 跟 toolbar button icon 不一致
                //   之前: popover 3 row 用硬编码 icon (calendar / ruler / arrow.up.arrow.down)
                //     - 导入时间: popover "calendar" vs toolbar clock.fill/clock ❌
                //     - 文件大小: popover "ruler" vs toolbar arrow.down.circle.fill/arrow.up.circle ❌
                //     - 自定义: popover "arrow.up.arrow.down" vs toolbar arrow.up.arrow.down ✅
                //   bug: 用户在 popover 选"文件大小 ↓ 最大", toolbar 显示 arrow.down.circle.fill
                //     popover 仍然显示 ruler — 视觉"换页"感, 跟 Photos 真版 icon 一致性范式不符
                //   修: 改用 sortOption.toolbarIcon (V6.96.8 已字段+方向双信号) — 跟 toolbar 100% 对齐
                //     - 导入时间行: 当前 sortOption 若是 importedAtDesc → clock.fill, importedAtAsc → clock
                //       若未选 (例如 fileSizeDesc 时), 用导入时间默认 desc 方向 clock.fill
                //     - 文件大小行: 当前 sortOption 若是 fileSizeDesc → arrow.down.circle.fill
                //       若未选, 用 fileSize 默认 desc 方向 arrow.down.circle.fill
                //     - 自定义排序行: 仍 arrow.up.arrow.down (无方向)
                VStack(alignment: .leading, spacing: 0) {
                    sortFieldRow(
                        icon: (sortOption == .importedAtDesc || sortOption == .importedAtAsc)
                            ? sortOption.toolbarIcon
                            : SortOption.importedAtDesc.toolbarIcon,  // 默认 desc 方向
                        name: "导入时间",
                        isActive: sortOption == .importedAtDesc || sortOption == .importedAtAsc,
                        direction: sortOption == .importedAtDesc ? "↓ 最新" : sortOption == .importedAtAsc ? "↑ 最早" : nil
                    )
                    .onTapGesture {
                        if sortOption == .importedAtDesc { sortOption = .importedAtAsc }
                        else { sortOption = .importedAtDesc }
                        showingSortPopover = false
                    }
                    Divider().padding(.vertical, 2)
                    sortFieldRow(
                        icon: (sortOption == .fileSizeDesc || sortOption == .fileSizeAsc)
                            ? sortOption.toolbarIcon
                            : SortOption.fileSizeDesc.toolbarIcon,  // 默认 desc 方向
                        name: "文件大小",
                        isActive: sortOption == .fileSizeDesc || sortOption == .fileSizeAsc,
                        direction: sortOption == .fileSizeDesc ? "↓ 最大" : sortOption == .fileSizeAsc ? "↑ 最小" : nil
                    )
                    .onTapGesture {
                        if sortOption == .fileSizeDesc { sortOption = .fileSizeAsc }
                        else { sortOption = .fileSizeDesc }
                        showingSortPopover = false
                    }
                    Divider().padding(.vertical, 2)
                    sortFieldRow(
                        icon: SortOption.customOrder.toolbarIcon,
                        name: "自定义排序",
                        isActive: sortOption == .customOrder,
                        direction: nil
                    )
                    .onTapGesture { sortOption = .customOrder; showingSortPopover = false }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverMedium)
                .accessibilityLabel("排序选项")
            }
        }
        // V6.96.18 (P1-5 polish): view mode 改 Photos 真版 segmented Picker
        //   之前: button + popover (3 段 viewMode, 跟 sort 同样设计)
        //   Photos 真版: toolbar 中间是 segmented "年/月/所有照片" — 3 段直接显示在 toolbar
        //     用户一眼看到当前 viewMode, 点 segmented 段直接切
        //     不用 popover 嵌套 — 跟 SettingsView V6.89 CategoryTabBar (.segmented) 同款
        //   改: Picker("视图", selection: $viewMode).pickerStyle(.segmented)
        //     - 3 段 button (网格/列表/时间线) 横向并排 — 选中态系统 tint
        //     - icon only 模式 (跟 toolbar 整体 icon 风格统一)
        //     - .labelsHidden() (Picker API 要求 label 但视觉隐藏)
        //   视觉对比: 之前 (单 button + popover 2 步) vs 现在 (segmented 1 步, 选中态永久可见)
        //   行为 0 改: viewMode binding 不变, 3 mode 切换 100% 等价
        // V6.96.25 (P2-9 polish): 切换 viewMode 时整 segmented Picker 加 .symbolEffect(.bounce)
        //   之前: 点 segmented 段, 选中态系统 tint 切换, 但 SF Symbol 0 动画
        //   Photos 真版 (macOS Sonoma+) segmented 段切换有 subtle bounce 反馈
        //     年/月/所有照片 切换时新选中段 icon 微弹一下
        //   改: Picker 内 ForEach 段 SF Symbol 加 .symbolEffect(.bounce.down, value: viewMode)
        //     viewMode 变化触发整 segmented 的 bounce, 视觉锤强化
        //   性能: 3 个 SF Symbol 共享同一 symbolEffect 引擎, 0 开销
        ToolbarItem(placement: .automatic) {
            Picker("视图", selection: $viewMode) {
                ForEach(ViewMode.allCases) { mode in
                    Image(systemName: mode.icon)
                        .tag(mode)
                        .symbolEffect(.bounce.down, value: viewMode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("视图模式")
            .accessibilityLabel("视图")
        }
    }

    // V-4 T1 段 3: 布局控制 (.automatic) — 缩略图大小 stepper
    //   V6.96.1 (P0-1 polish): 改 Photos 真版 [ - ] [ + ] 纯 2 段 visual group
    //   V6.96.2 (P0-1.1 polish): 从 selection 组抽离,变成独立 visual group
    //     之前 V6.96.1: zoom 跟 selection (导出/删除/快速查看) 同一 .automatic 段,视觉上挨着
    //     Photos 真版 view options: 缩放控件在右侧,跟 share/edit 视觉隔开 (中间有 separator)
    //     SwiftUI macOS toolbar 限制: 同 placement 的 ToolbarItem 视觉上连续,无法直接"插 separator"
    //     改: zoom ToolbarItem 前面加 Spacer().frame(width: 8) (制造视觉空隙) + 强化 capsule
    //         (.quaternary 35% → 50% — 视觉上"独立浮岛"vs selection 段 button 散点)
    //     视觉对比:
    //       - 前: [导出] [删除] [预览]  [-]  [+]  [导入]  (zoom 跟 selection 视觉连续)
    //       - 后: [导出] [删除] [预览]   |   [-]  [+]   [导入]  (zoom 独立,中间空隙)
    //     数据 binding 0 改,layoutSection 内部 layout 0 改
    @ToolbarContentBuilder
    private func layoutSection() -> some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            // V6.96.3 (P0-1.2 polish): zoom 段独立 visual group — 加 visible vertical separator
            //   V6.96.2 用 8pt Spacer 用户实测"看不到",8pt 空隙太窄
            //   V6.96.1 用 50% capsule fill 也不够明显
            //   Photos 真版 view options 跟 selection 段: 中间有 1pt vertical Divider
            //     18pt 高 (跟 toolbar 内部可视高度一致),tertiary 30% opacity
            //   改: 替换 8pt Spacer → visible Divider 1pt × 18pt
            //     + spacer 加大到 6pt (separator 跟 zoom 浮岛呼吸)
            //     + capsule fill 50% → 60% (进一步视觉权重)
            //   视觉对比:
            //     - 前: [selection 3 btn]   [ - ] │ [ + ]   [import]   (8pt 不可见)
            //     - 后: [selection 3 btn]  │  [ - ] │ [ + ]  [import]  (显式 separator)
            //   Photos 真版段间 separator: Divider().frame(width: 1, height: 18).overlay(.tertiary.opacity(0.3))
            // V6.96.3 fix: let density 提到外层 HStack scope,供 .help() / .accessibilityValue() 访问
            let density = ThumbnailDensity.nearest(to: thumbnailSize)
            // V6.96.5: 段前 0pt padding — 视觉空隙由独立 spacer ToolbarItem 负责 (在 toolbarContent 里)
            //   V6.96.3 用了 leading visible Divider 跟 selection 段视觉冲突
            //   V6.96.4 改用 .padding(.leading, 12) 但 SwiftUI 经常 strip 掉
            //   V6.96.5 改用独立 16pt Color.clear ToolbarItem (在 toolbarContent 里,见上)
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    // 左 button — smaller (Photos 真版: chevron.left 11pt)
                    Button {
                        if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
                            thumbnailSize = prev.size
                        }
                    } label: {
                        // V6.96.30 (P2-14 polish): 缩小 button 加 .symbolEffect(.bounce.left)
                        //   chevron.left (缩小) 视觉方向 ←, bounce 跟方向反向 .bounce.left
                        //   value: thumbnailSize — 缩放动作触发 bounce
                        //   跟 V6.96.28 back/forward bounce 行为同模式
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                            .symbolEffect(.bounce.down, value: thumbnailSize)
                    }
                    .buttonStyle(.plain)
                    .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
                    .help("缩小缩略图 (⌘-) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
                    .accessibilityLabel("缩小缩略图")
                    // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                    .accessibilityHint("减小缩略图尺寸")
                    .focusable()
                    .focusEffectDisabled(false)

                    // 段内分隔线 — 切分 [ - ] 跟 [ + ]
                    Divider()
                        .frame(width: 1, height: 14)
                        .overlay(.tertiary.opacity(0.4))

                    // 右 button — larger (Photos 真版: chevron.right 11pt)
                    Button {
                        if let next = ThumbnailDensity.larger(than: thumbnailSize) {
                            thumbnailSize = next.size
                        }
                    } label: {
                        // V6.96.30: 放大 button 加 .symbolEffect(.bounce.right)
                        //   chevron.right (放大) 视觉方向 →, bounce 跟方向同向 .bounce.right
                        //   跟 V6.96.28 back (← bounce.right) 视觉方向一致: 前进 = 放大 = 右
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                            .symbolEffect(.bounce.down, value: thumbnailSize)
                    }
                    .buttonStyle(.plain)
                    .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
                    .help("放大缩略图 (⌘+) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
                    .accessibilityLabel("放大缩略图")
                    // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                    .accessibilityHint("增大缩略图尺寸")
                    .focusable()
                    .focusEffectDisabled(false)
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
                .background(
                    // V6.96.3: 50% → 60% opacity — zoom 段视觉权重进一步提升
                    Capsule().fill(.quaternary.opacity(0.6))
                )
            }
            // V6.96.5: 段前 0pt padding (改用独立 spacer ToolbarItem 加大视觉空隙)
            //   .padding(.leading, 12) 在 ToolbarItem 内可能被 SwiftUI 忽略 / 不生效
            //   改: 在 toolbarContent 里 selection 跟 zoom 中间插一个 Color.clear spacer (16pt)
            //   SwiftUI 会把它当成独立 ToolbarItem, 自动分配空间
            .help("缩略图大小 · \(density.label) · \(Int(thumbnailSize)) pt")
            .accessibilityElement(children: .combine)
            .accessibilityLabel("缩略图大小")
            .accessibilityValue("\(density.label), \(Int(thumbnailSize)) pt")
        }
    }

    // V-4 T1 段 4: 主操作 (.primaryAction) — 分享 / 收藏 / 导入
    //   Photos 真版: 主操作 (分享/编辑/导入) 在最右 primaryAction 区
    //   V6.96.10 (P0-2 + P0-3): 段内 3 button (share/favorite/import) 跟 Photos 真版 share/edit/import 对应
    //     之前 V6.95.16.14: 单 import button,工具栏最右显得"空"
    //     现在: 3 button 段,import 进度跑时 button 变 xmark (取消)
    //   视觉顺序: [分享] [收藏] [导入] — Photos 真版 right cluster 范式
    //   share/favorite 跟 selection 联动: selectionEmpty 时 disabled (跟 selection 段 button 一致)
    //   import button 始终 enabled,进度跑时变 cancel icon + 调 onImportCancel
    @ToolbarContentBuilder
    private func importSection() -> some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            // V6.96.10 (P0-2): 分享 button — 弹 NSSharingServicePicker
            //   icon: square.and.arrow.up (跟 selection 段导出同 icon 但语义不同 — 导出是 save to disk,分享是 system share sheet)
            //   Photos 真版: share 在右 cluster 跟 import 同段
            //   这里用 square.and.arrow.up (跟 selection 段导出视觉对齐,统一导出/分享 icon)
            Button { toolbarActions.onShare() } label: {
                // V6.96.31 (P2-15 polish): 分享 button 加 .symbolEffect(.bounce) 视觉锤
                //   1-shot action, 无 toggle 状态 — 走 V6.96.26 more menu 同模式
                //   .nonRepeating 首次 bounce — 视觉锤强化"分享操作已触发"
                //   share sheet 弹起有 system 动画, button bounce 跟 sheet 同步
                // V6.95.53.23 (P5+1 hotfix #23): 分享 icon 改 arrowshape.turn.up.forward.fill
                //   修工具欄"重複 share 按鈕"bug (跟 selection 段 export 同 square.and.arrow.up icon)
                //   之前: share 用 square.and.arrow.up,跟 export (L530) 同 icon — 用戶視覺"2 個 share 按鈕"
                //   修: share 改 arrowshape.turn.up.forward.fill (跟 iOS ShareLink 同款)
                //     export 保留 square.and.arrow.up (save to disk 語義)
                //     視覺差異: arrowshape (筆直向上箭頭) vs square.and.arrow.up (方框+箭頭) — 完全不同
                //   行為 0 改: 點擊仍調 toolbarActions.onShare() 彈 NSSharingServicePicker
                Label("分享", systemImage: "arrowshape.turn.up.forward.fill")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, options: .nonRepeating)
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty)
            .help("分享选中照片 (⌘⇧E)")
            .accessibilityLabel("分享")

            // V6.96.10 (P0-2): 收藏 button — 把选中照片评分设为 5 (Photo.isFavoriteComputed 语义)
            //   icon: heart / heart.fill 跟 selected 状态联动 (Photos 真版 heart toggle)
            //   selected 状态: isToggleFavorite = selection 全是 favorite (>=5 stars)
            //   Photos 真版: 收藏 button 在 sidebar 段 + 工具栏,跟 isFavorite 双向联动
            //   toggle: 当前全是 favorite → 全部设为 0;否则全部设为 5
            // V6.96.10 (P0-2 polish): 收藏 button 用 outline heart (跟 Photos 真版 toolbar love icon 一致)
            //   选中态 (rating 5) 视觉锤走 sidebar 段 / 菜单 / 角标 — toolbar 极简不画 fill 切换
            //   ContentView onFavorite 内部判 allFavorited toggle 行为
            Button {
                toolbarActions.onFavorite()
                // V6.96.31: favorite toggle 触发 favTick +1 — 视觉锤 feedback
                favTick &+= 1
            } label: {
                // V6.96.31: 收藏 button 加 .symbolEffect(.bounce) 视觉锤
                //   favorite 有 toggle 语义, 走 V6.96.28 navTick 同模式 (累加 trigger)
                //   value: favTick — 每次 toggle 触发 bounce
                //   Photos 真版: heart icon bounce on toggle (Sonoma+ 实测)
                Label("收藏", systemImage: "heart")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: favTick)
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty)
            .help("收藏选中照片 (评分 5)")
            .accessibilityLabel("收藏")

            // V6.95.16.14 (用户反馈 hotfix): 取消导入按钮变进度条
            //   之前: importProgress > 0 时按钮 label 改 ProgressView + 百分比文字 (V6.95.4 V-2.5)
            //   问题: 按钮 label 切换让导入按钮位置/宽度变化, 视觉跳变, 工具栏不整齐
            //   修: 按钮永远显示 Label icon (跟其他 toolbar 按钮一致), 进度条独立到 progressSection
            // V6.96.10 (P0-3): import button 进度跑时变 xmark.circle (Photos 真版取消 button)
            //   icon: square.and.arrow.down (idle) ↔ xmark.circle.fill (importing)
            //   action: idle → onImport, importing → onImportCancel
            //   视觉锤: 用户看到 button 变 xmark 就知道"现在能取消"
            if importProgress > 0 {
                Button { toolbarActions.onImportCancel() } label: {
                    Label("取消导入", systemImage: "xmark.circle.fill")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                        .symbolRenderingMode(.hierarchical)  // 取消 icon fill 跟 outline 视觉对比强烈
                        .foregroundStyle(.red)  // destructive 视觉锤 (Photos 真版取消 button 红色)
                }
                .toolbarSymbolButton()
                .help("取消导入 (⌘.)")
                .accessibilityLabel("取消导入")
            } else {
                Button { toolbarActions.onImport() } label: {
                    Label("导入", systemImage: "square.and.arrow.down")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .help("导入 (⌘O)")
                .accessibilityLabel("导入")
            }
        }
        // V6.95.1 (Part 6): 删 .primaryAction ⓘ 注释 — 详情面板已从主窗口整体移除
        //   单图详情列由 ImmersivePhotoView 内置 (i 键 toggle 320pt 右列)
        //   V6.95.16.14: 主窗口 toolbar 维持 8 项, 进度条单独段 (progressSection, 见下)
        //   V6.96.10: primaryAction 段从 1 button 升到 3 button (share/favorite/import)
    }

    // V6.96.15 (P0-3): moreMenuSection — toolbar ... 菜单 Photos 真版范式
    //   装 4 个操作: 旋转 (左/右) / 在 Finder 中显示 / 标注
    //   V6.94.1 已有 onMarkup callback — 这里复用
    //   onRevealInFinder / onRotateLeft / onRotateRight 走 ToolbarActions 新 callback
    //   placement: .automatic — 跟其他 toolbar 段同段,视觉连续
    //   位置: filterSection 之后, progressSection 之前 — Photos 真版 ... 按钮在右 cluster
    @ToolbarContentBuilder
    private func moreMenuSection() -> some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Menu {
                Button {
                    toolbarActions.onRotateLeft()
                } label: {
                    Label("向左旋转", systemImage: "rotate.left")
                }
                .disabled(selectionEmpty)
                Button {
                    toolbarActions.onRotateRight()
                } label: {
                    Label("向右旋转", systemImage: "rotate.right")
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onRevealInFinder()
                } label: {
                    Label(Copy.revealInFinder, systemImage: "folder")
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onMarkup()
                } label: {
                    Label("标注…", systemImage: "pencil.tip.crop.circle")
                }
                .disabled(selectionEmpty)
            } label: {
                // V6.96.26 (P2-10 polish): more menu button 加 .symbolEffect(.bounce) 视觉锤
                //   之前 V6.96.15 (P0-3): more menu 0 视觉锤, button 0 动画, .help 只有 "更多操作"
                //   Photos 真版 (macOS Sonoma+) Menu button: NSMenu 自身展开有 system 动画
                //     跟 filter/sort/view mode bounce 看似脱节, 但 Photos 真版 Menu button 0 bounce
                //   改: 加 .symbolEffect(.bounce.down) 无 value
                //     SwiftUI 首次 redraw 触发一次 bounce — 视觉锤强化"这里有更多操作"
                //     之后稳定 0 频繁 bounce (Menu button 不会频繁 redraw)
                //   性能: 0 开销 (首次 bounce 一次性触发)
                //   替代方案否决: ⇧⌘M 快捷键 — 需要额外 keyboardShortcut 绑定, 跨 menu/View 多处
                //     单 toolbar polish 加 1 个全 app 快捷键 scope 太大, 留 V1.1 单独 PR
                Label("更多", systemImage: "ellipsis.circle")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, options: .nonRepeating)
            }
            .help("更多操作")
            .accessibilityLabel("更多")
        }
    }

    // V6.95.16.14 (用户反馈 hotfix): 进度条独立段 (.secondaryAction)
    //   之前进度条在导入按钮内, 让按钮位置/宽度变化 (label 切换)
    //   修: 进度条独立段, 跟 layoutSection (slider) 同 .secondaryAction 区
    //   Photos 真版: 进度条常驻工具栏右部, 导入按钮始终是 icon — 视觉一致
    //   只在 importProgress > 0 时渲染, 不抢空间
    @ToolbarContentBuilder
    private func progressSection() -> some ToolbarContent {
        if importProgress > 0 {
            ToolbarItemGroup(placement: .secondaryAction) {
                HStack(spacing: Spacing.xs) {
                    ProgressView(value: importProgress)
                        .progressViewStyle(.linear)
                        .frame(width: 80)
                    // V6.95.4: 进度文字 12pt captionPlus + 等宽数字
                    //   11pt 偏小, 12pt 是 macOS 真版 toolbar 进度文字尺寸
                    Text("\(Int(importProgress * 100))%")
                        .font(Typography.captionPlus.monospacedDigit())
                        .foregroundStyle(Surface.textSecondary)
                }
                .help("导入进度 \(Int(importProgress * 100))%")
                .accessibilityElement(children: .combine)
                .accessibilityLabel("导入进度")
                .accessibilityValue("\(Int(importProgress * 100))%")
            }
        }
    }

    var body: some View {
        // V6.95.1 (Part 6): 删 detail 列 (主窗口只留 sidebar │ content)
        //   NavigationSplitView 两栏模式 — sidebar 折叠/列宽仍走原生 API
        //   单图详情已迁 ImmersivePhotoView 内 HStack 右列 (320pt, i 键 toggle)
        // V6.96.15 (P0-1): NavigationSplitView 加 columnVisibility 绑定
        //   之前: NavigationSplitView 自动管理 sidebar, @AppStorage 改了不会自动收起
        //   现在: .navigationSplitViewColumnWidth + .columnVisibility (showSidebar derived)
        //   toolbar button toggle showSidebar → @AppStorage 响应 → @State columnVisibility 同步
        //   NavigationSplitView 听 columnVisibility 自动收起/展开 sidebar
        //   bidirectional: 用户拖 sidebar 关闭 → columnVisibility = .detailOnly → @AppStorage 也写回
        NavigationSplitView(columnVisibility: $sidebarColumnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 160, ideal: 220, max: 320)
        } detail: {
            center
        }
        // V6.96.15 (P0-1): showSidebar ↔ sidebarColumnVisibility 双向同步
        //   showSidebar (toolbar button 改) → sidebarColumnVisibility = showSidebar ? .all : .detailOnly
        //   sidebarColumnVisibility (用户拖动 sidebar 关闭) → showSidebar = (visibility == .all)
        //   两路都同步, 视觉一致 (toolbar button 状态跟实际 sidebar 状态匹配)
        .onChange(of: showSidebar) { _, newValue in
            sidebarColumnVisibility = newValue ? .all : .detailOnly
        }
        // V6.96.32 (P2-16 polish): importProgress 0/非0 边界触发 importTick 累加
        //   监听 importProgress 从 0 → >0 (导入开始) 和 >0 → 0 (导入完成) 两个边界
        //   importTick += 1 → 双 Button (.nonRepeating) bounce 视觉锤
        .onChange(of: importProgress) { oldValue, newValue in
            // 边界检测: 0 → 非0 OR 非0 → 0 触发 tick
            let wasImporting = oldValue > 0
            let isImporting = newValue > 0
            if wasImporting != isImporting {
                importTick &+= 1
            }
        }
        .onChange(of: sidebarColumnVisibility) { _, newValue in
            let computed = (newValue != .detailOnly)
            if showSidebar != computed {
                showSidebar = computed
            }
        }
        // V6.93: 删 L243-247 重复的导出 ToolbarItem — toolbarContent 已包含导出 button (L111-113)
        //   V6.83 revert toolbar 分组时遗留的兜底代码, 一直未清, 导致 toolbar 有 2 个相同导出 button
        //   toolbarContent 是私有 @ToolbarContentBuilder 包含 9 个 ToolbarItem (导出/删除/预览/筛选/排序/视图/slider/导入/回退 export 兜底)
        //   删重复后 .toolbar { toolbarContent } 单一来源, 跟 segmented Picker(.segmented) 单一来源模式一致
        .toolbar { toolbarContent()
            }
        // V6.95.12 (V-4 P2 T11): toolbar 浮动模式 — conditional modifier
        //   false: 系统默认 (跟 V6.85 现状一致)
        //   true: .thickMaterial 玻璃 + 顶部 padding 留白 (Photos 真版"floating" 近似)
        //   SwiftUI 限制: 真 floating capsule 需 AppKit NSToolbar + custom NSView, 此处用
        //   .thickMaterial + padding 模拟"浮岛感" — 视觉接近 Photos 真版浮动模式
        .modifier(FloatingToolbarModifier(isEnabled: floatingToolbar))
        .searchable(text: $searchText, placement: .toolbar, prompt: Copy.searchPlaceholder) {
            // V6.74.4: 搜索自动建议 — 显示最近 20 个搜索词 (Photos / Finder 范式)
            //   点 suggestion → searchCompletion 自动填入 searchText → 走 binding setter
            ForEach(recentSearches, id: \.self) { recent in
                Text(recent)
                    .searchCompletion(recent)
            }
            // V6.74.4: 清空最近搜索 — suggestion 末尾 button (History 概念)
            if !recentSearches.isEmpty {
                Divider()
                Button(Copy.clearRecentSearches) {
                    recentSearches = []
                }
            }
        }
        .onSubmit(of: .search) { onSearchSubmit(searchText) }
        .scrollDisabled(isBoxSelecting)
        // V6.85: 取消 toolbar 磨砂玻璃效果
        //   V6.84 加的 .toolbarBackground(.bar, for: .windowToolbar) 用户实测仍觉得磨砂感过重
        //   改成走系统默认 toolbar 样式 (无额外 background) — 跟 V6.80 之前 V6.62 一样
        //   保留 .toolbarRole(.editor) — editor role 影响 item 视觉锤/间距, 跟磨砂玻璃独立
        //   macOS 系统默认 toolbar 已有微妙 separator/divider, 不需要 SwiftUI 手动铺材质
        .toolbarRole(.editor)  // macOS 14+ — editor toolbar role (Photos 真版)
        // V6.95.50 (drop import bug fix): .onDrop(of: [.fileURL]) → .dropDestination(for: URL.self)
        //   之前: .onDrop(of: [.fileURL]) 跟 cell .draggable 的 ProxyRepresentation(fileURL) 同 type
        //         → 用户拖选已选 cell 时外层 onDrop 也识别 fileURL → isDropTargeted=true → 弹 import overlay
        //         (用户反馈 "拖选照片时弹出来导入提示")
        //   现在: .dropDestination(for: URL.self) 走 SwiftUI Transferable API (新),
        //         内部 self-source check 识别 "这是从自己 cell 拖出的", 不触发外部 drop target
        //         拖外部 fileURL (Finder) 仍然正常触发 import
        //   范式: macOS 14+ 推荐 .dropDestination(for:) 替代 .onDrop(of:)
        .dropDestination(for: URL.self) { urls, _ in
            // 调用原 onDrop callback 处理
            // 包装为 NSItemProvider 兼容 — 内部 importVM.handleDrop 接受 [NSItemProvider]
            // V6.95.50: 简化 — 直接处理 URL 列表
            let providers = urls.map { url in
                NSItemProvider(object: url as NSURL)
            }
            return onDrop(providers)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .overlay {
            if isDropTargeted {
                dropOverlay
                    .transition(.opacity)
            }
        }
    }

    // V6.80: 暂不引入 toolbarBackground API — SDK 签名未实测验证, 后续 V6.81+ 实施
    private func sortFieldRow(icon: String, name: String, isActive: Bool, direction: String?) -> some View {
        HStack {
            Label(name, systemImage: icon).font(Typography.body).foregroundStyle(isActive ? .primary : .secondary)
            Spacer()
            if let dir = direction {
                Text(dir).font(Typography.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(isActive ? Surface.selected(for: colorScheme) : Color.clear)
        // V6.95.32 (polish P1-2 残部): 4pt → Radius.xs (V6.63 P5.2 已加 token)
        //   sortFieldRow 选中态背景层圆角, 跟 viewMode popover item 同族
        //   macOS sort menu 选中态 4pt 是 NSMenuItem 内置范式
        .cornerRadius(Radius.xs)
        .contentShape(Rectangle())
    }

    // MARK: - Drop Overlay

    private var dropOverlay: some View {
        ZStack {
            Rectangle()
                .fill(Material.dropOverlay)
                .opacity(0.95)
            RoundedRectangle(cornerRadius: Radius.floating)
                .strokeBorder(
                    Color.accentColor,
                    style: StrokeStyle(lineWidth: 4, dash: [8, 4])
                )
                .padding(Spacing.sm)
            VStack(spacing: Spacing.md) {
                Image(systemName: "square.and.arrow.down.fill")
                    .font(Typography.emptyStateIconLarge)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                Text(Copy.dropReleaseToImport)
                    .font(Typography.title.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(Copy.dropSupportedTypes)
                    .font(Typography.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .allowsHitTesting(false)
    }
}

// V6.95.12 (V-4 P2 T11): FloatingToolbarModifier — toolbar 浮动 capsule 模式
//   Photos 真版: 浮动 toolbar 圆角 capsule + 玻璃材质 + 顶部居中
//   SwiftUI 限制: macOS 14+ 无原生 floating toolbar API, 用 .toolbarBackground(.thickMaterial) + 顶部 padding 近似
//   视觉对比:
//     - 系统模式 (isEnabled=false): macOS 标准 toolbar — 跟 V6.85 现状一致
//     - 浮动模式 (isEnabled=true): thickMaterial 玻璃 + toolbar 上方 12pt 留白 — 浮岛感
//   风险 (已知):
//     - toolbar 浮动时窗口拖动可能受影响 (Photos 真版也受, 用 window drag area 缓解)
//     - 跟 V-4 P0 4 段物理分段不冲突 (placement placement 独立, 跟 background 无关)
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
