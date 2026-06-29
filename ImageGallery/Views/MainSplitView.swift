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
    @State private var showingFilter = false
    // V6.95.3 (visual V-1.1): colorScheme 注入 — popover row 选中态走 Surface.selected(for:)
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingSortPopover = false
    @State private var showingViewPopover = false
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

    // V6.95.6 (V-4 T1): toolbar 4 段物理分段 — Photos.app 真版 macOS toolbar 结构
    //   段 1 (selection)   .automatic        — 导出/删除/预览 (对选中照片的操作)
    //   段 2 (filter)     .principal        — 筛选/排序/视图 (视图控制, 中间)
    //   段 3 (layout)     .secondaryAction  — 缩略图大小 slider (单独段, 视觉上隔开)
    //   段 4 (import)     .primaryAction    — 导入 (主操作, 最右)
    //   SwiftUI macOS 按 placement 自动加 segment separator, 不用手写 Divider
    //
    //   V-4 T1 实施: 拆 4 个 private computed, 每段独立 type-check
    //   (V6.84 教训: 单大 @ToolbarContentBuilder 触发 60s SwiftUI 推断递归超时)
    //   段间 for 拼接避免 8 个 ToolbarItem 单 computed 链
    //
    //   顺序与 Photos 真版对应:
    //   - 选中操作组左对齐 (跟 sidebar 视觉延续)
    //   - 视图控制组居中 (焦点区域)
    //   - 布局控制组次右 (细颗粒度控制)
    //   - 主操作组最右 (Photos 真版: 导入 = 跟分享/编辑同一主操作区)

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        selectionSection
        filterSection
        layoutSection
        // V6.95.16.14: progressSection 放在 layoutSection 跟 importSection 之间
        //   视觉顺序: 选择 (左) → 视图 (中) → slider + progress (中右) → 导入 (右 primaryAction)
        progressSection
        importSection
    }

    // V-4 T1 段 1: 选择操作 (.automatic) — 导出/删除/预览
    @ToolbarContentBuilder
    private var selectionSection: some ToolbarContent {
        // 2026-06-29 P0-B2: 3 button 合并单 ToolbarItemGroup, 内 HStack spacing 4pt
        //   之前: 3 个独立 ToolbarItemGroup(.automatic), SwiftUI 自动加 segment gap (~8pt), 视觉"散"
        //   修后: 单 group + HStack 4pt 间距, 7 button 视觉紧凑 — Photos 真版 toolbar 范式
        ToolbarItem(placement: .automatic) {
            HStack(spacing: 4) {
                Button { toolbarActions.onExport() } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .help("导出")
                .accessibilityLabel("导出")
                Button { toolbarActions.onDelete() } label: {
                    Label("删除", systemImage: "trash")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help("删除")
                .accessibilityLabel("删除")
                Button { toolbarActions.onQuickLook() } label: {
                    Label("预览", systemImage: "eye")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty || !selectionSingle)
                .help("快速查看 (空格)")
                .accessibilityLabel("预览")
            }
        }
    }

    // V-4 T1 段 2: 视图控制 (.principal) — 筛选/排序/视图
    //   .principal 放中央焦点区, Photos 真版中间放"显示选项"类按钮
    //   sort / view 用 .environment(\.toolbarToggled, ...) 走 T2 选中态视觉锤
    @ToolbarContentBuilder
    private var filterSection: some ToolbarContent {
        ToolbarItemGroup(placement: .principal) {
            Button { showingFilter.toggle() } label: {
                Label("筛选", systemImage: "line.3.horizontal.decrease.circle")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
            }
            .toolbarSymbolButton()
            .help("筛选")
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
        ToolbarItemGroup(placement: .principal) {
            // V6.95.6 (V-4 T2): sort popover 打开时高亮 — Photos 真版 sort 选中态视觉锤
            //   .environment 必须在 .toolbarSymbolButton() 之前, 状态才能进 ButtonStyle
            // V6.95.6 (V-4 T2 修正): .environment 必须在 .toolbarSymbolButton() 之后
            //   .toolbarSymbolButton() 是 `extension Button` 上的方法, .environment 返回 some View
            //   SwiftUI modifier 链在 View tree 上组合, ButtonStyle 的 @Environment 仍能读
            //   跟 handoff 注释"必须在 Button 主体上注入"语义不同 — environment 是 tree propagation, 不是类型层面
            Button { showingSortPopover.toggle() } label: {
                Label("排序", systemImage: sortOption.toolbarIcon)
                    .font(.system(size: LayoutMetrics.toolbarIcon))
            }
            .toolbarSymbolButton()
            .environment(\.toolbarToggled, showingSortPopover)
            .help("排序")
            .accessibilityLabel("排序")
            .popover(isPresented: $showingSortPopover) {
                VStack(alignment: .leading, spacing: 0) {
                    sortFieldRow(icon: "calendar", name: "导入时间",
                                  isActive: sortOption == .importedAtDesc || sortOption == .importedAtAsc,
                                  direction: sortOption == .importedAtDesc ? "↓ 最新" : sortOption == .importedAtAsc ? "↑ 最早" : nil)
                        .onTapGesture {
                            if sortOption == .importedAtDesc { sortOption = .importedAtAsc }
                            else { sortOption = .importedAtDesc }
                            showingSortPopover = false
                        }
                    Divider().padding(.vertical, 2)
                    sortFieldRow(icon: "ruler", name: "文件大小",
                                  isActive: sortOption == .fileSizeDesc || sortOption == .fileSizeAsc,
                                  direction: sortOption == .fileSizeDesc ? "↓ 最大" : sortOption == .fileSizeAsc ? "↑ 最小" : nil)
                        .onTapGesture {
                            if sortOption == .fileSizeDesc { sortOption = .fileSizeAsc }
                            else { sortOption = .fileSizeDesc }
                            showingSortPopover = false
                        }
                    Divider().padding(.vertical, 2)
                    sortFieldRow(icon: "arrow.up.arrow.down", name: "自定义排序",
                                  isActive: sortOption == .customOrder, direction: nil)
                        .onTapGesture { sortOption = .customOrder; showingSortPopover = false }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverMedium)
                .accessibilityLabel("排序选项")
            }
        }
        ToolbarItemGroup(placement: .principal) {
            // V6.95.6 (V-4 T2): view popover 打开时高亮 — Photos 真版 view 选中态视觉锤
            // V6.95.6 (V-4 T2 修正): 跟 sort 同一理由, .environment 放在 .toolbarSymbolButton() 之后
            Button { showingViewPopover.toggle() } label: {
                Label("视图", systemImage: viewMode.icon)
                    .font(.system(size: LayoutMetrics.toolbarIcon))
            }
            .toolbarSymbolButton()
            .environment(\.toolbarToggled, showingViewPopover)
            .help("视图模式")
            .accessibilityLabel("视图")
            .popover(isPresented: $showingViewPopover) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(ViewMode.allCases) { mode in
                        Button { viewMode = mode; showingViewPopover = false } label: {
                            Label(mode.label, systemImage: mode.icon).font(Typography.body)
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        // V6.95.4 (visual V-2.6): popover row padding 走 PopoverMetrics
                        //   12pt 跟 Spacing.md 等值, 但语义是"popover row", token 化更明确
                        .padding(.horizontal, PopoverMetrics.padding).padding(.vertical, 5)
                        .background(mode == viewMode ? Surface.selected(for: colorScheme) : Color.clear)
                        // V6.95.32 (polish P1-2 残部): 4pt → Radius.xs (V6.63 P5.2 已加 token)
                        //   popover item 选中态背景层圆角, 跟 KeyboardShortcutsSheet 4pt chip 同族
                        //   macOS popover item 选中态 4pt 是 NSMenuItem 内置范式
                        .cornerRadius(Radius.xs)
                    }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverNarrow)
                .accessibilityLabel("视图模式")
            }
        }
    }

    // V-4 T1 段 3: 布局控制 (.secondaryAction) — 缩略图大小 slider 单独段
    //   V6.79: toolbar 缩略图大小控件 — 1 个 Slider 替代 +- 两个 button
    //   绑 settings.thumbnailSize (持久化), 100...250 step 10 (跟 Settings 一致)
    //   SettingsView slider 已删 (V6.79.2), toolbar 唯一入口
    //   Photos 真版 view options 模式: toolbar 内嵌 slider (SwiftUI Slider 在 macOS 是 NSSlider)
    @ToolbarContentBuilder
    private var layoutSection: some ToolbarContent {
        // 2026-06-29 P0-B3: slider 改 .secondaryAction → .automatic
        //   之前: slider 在 .secondaryAction 段, 跟前后 button 视觉断层 (有 segment gap)
        //   修后: .automatic, 跟 filter/import 同一段, 视觉连续 — Photos 真版 slider 范式
        ToolbarItem(placement: .automatic) {
            // V6.95.41 (P0-1+P1-4 toolbar polish): slider 套 capsule + S/L 端点 hint
            //   P0-1 之前: slider 直接放 toolbar, 跟前/后按钮视觉平铺, 缺乏"控件容器感"
            //   P0-1 修法: 套 .quaternary 35% Capsule 容器, 内 padding 4×8 — Photos 真版 view options 滑块范式
            //   P1-4 加分: slider 左右各 9pt caption2 "S" "L" 端点 hint (Photos 真版 view options 也用 min/max 文字)
            //   视觉:  [S  ●─────────  L  200]  — 胶囊 + 端点 + 数值, 一眼明白"这个 slider 控大小"
            // V6.95.41.1 (toolbar polish 4 项):
            //   P0-1 胶囊饱满: padding(8,3) → padding(8,5) — 胶囊高 22pt → 26pt, slider thumb 居中
            //   P0-2 比例修正: HStack spacing Spacing.xs(4pt) → Spacing.sm(8pt) — 端点/slider/数字三组呼吸均匀
            //   P1-3 数字分隔: slider 后加 1pt Divider (14pt 高, tertiary 40% opacity) — 数字像独立"读数器"
            //   P1-4 slider 宽度: 120pt → 140pt — toolbar 内跟手更顺
            HStack(spacing: Spacing.sm) {
                Text("S")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
                Slider(value: $thumbnailSize, in: 100...250, step: 10)
                    .frame(width: 140)
                    .accessibilityLabel("缩略图大小")
                    .accessibilityValue("\(Int(thumbnailSize)) px")
                Text("L")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
                // V6.95.41.1: 1pt 分隔线 — slider 视觉跟数字切分
                //   Photos 真版 view options: 滑块跟读数器之间用细线分隔
                //   14pt 高 = chrome 内可视高度 (~22pt - 8pt 上下 padding)
                Divider()
                    .frame(height: 14)
                    .overlay(.tertiary.opacity(0.4))
                // V6.95.4 (visual V-2.5): toolbar 数值 11pt → 12pt (captionPlus + 等宽数字)
                //   V6.95.41.1: 36pt → 32pt — 前面有 Divider 视觉锚点, 数字不需那么宽
                Text("\(Int(thumbnailSize))")
                    .font(Typography.captionPlus.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 32, alignment: .trailing)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(.quaternary.opacity(0.35))
            )
            .help("缩略图大小 · \(Int(thumbnailSize)) px (范围 100-250)")
        }
    }

    // V-4 T1 段 4: 主操作 (.primaryAction) — 导入
    //   Photos 真版: 主操作 (分享/编辑/导入) 在最右 primaryAction 区
    //   导入 progress 模式: 进度条 + 百分比文字 替代 icon
    @ToolbarContentBuilder
    private var importSection: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            // V6.95.16.14 (用户反馈 hotfix): 取消导入按钮变进度条
            //   之前: importProgress > 0 时按钮 label 改 ProgressView + 百分比文字 (V6.95.4 V-2.5)
            //   问题: 按钮 label 切换让导入按钮位置/宽度变化, 视觉跳变, 工具栏不整齐
            //   修: 按钮永远显示 Label icon (跟其他 toolbar 按钮一致), 进度条独立到 progressSection
            Button { toolbarActions.onImport() } label: {
                Label("导入", systemImage: "square.and.arrow.down")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
            }
            .toolbarSymbolButton()
            .help("导入 (⌘O)").accessibilityLabel("导入")
        }
        // V6.95.1 (Part 6): 删 .primaryAction ⓘ 注释 — 详情面板已从主窗口整体移除
        //   单图详情列由 ImmersivePhotoView 内置 (i 键 toggle 320pt 右列)
        //   V6.95.16.14: 主窗口 toolbar 维持 8 项, 进度条单独段 (progressSection, 见下)
    }

    // V6.95.16.14 (用户反馈 hotfix): 进度条独立段 (.secondaryAction)
    //   之前进度条在导入按钮内, 让按钮位置/宽度变化 (label 切换)
    //   修: 进度条独立段, 跟 layoutSection (slider) 同 .secondaryAction 区
    //   Photos 真版: 进度条常驻工具栏右部, 导入按钮始终是 icon — 视觉一致
    //   只在 importProgress > 0 时渲染, 不抢空间
    @ToolbarContentBuilder
    private var progressSection: some ToolbarContent {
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
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 160, ideal: 220, max: 320)
        } detail: {
            center
        }
        // V6.93: 删 L243-247 重复的导出 ToolbarItem — toolbarContent 已包含导出 button (L111-113)
        //   V6.83 revert toolbar 分组时遗留的兜底代码, 一直未清, 导致 toolbar 有 2 个相同导出 button
        //   toolbarContent 是私有 @ToolbarContentBuilder 包含 9 个 ToolbarItem (导出/删除/预览/筛选/排序/视图/slider/导入/回退 export 兜底)
        //   删重复后 .toolbar { toolbarContent } 单一来源, 跟 segmented Picker(.segmented) 单一来源模式一致
        .toolbar { toolbarContent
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
