//  V6.126 (R-13 a11y P2 i18n 收口 P2-8): 30 个 a11y 字面量 → Copy
//    之前 V6.22.2 之前写的 30 个 .accessibilityLabel/.accessibilityHint 字面量统一走 i18n
//    25 个新 Copy key (a11yToolbarSidebar / Back / Forward / Export / Delete / Preview /
//    Filter / Sort / SortOptions / View / ZoomOut / ZoomIn / ThumbnailSize / Share /
//    Favorite / CancelImport / Import / More / ImportProgress / HideSidebar / ShowSidebar +
//    4 个 hint: BackHint / ForwardHint / ZoomOutHint / ZoomInHint)
//    density.label / importProgress value 留 inline (runtime interpolation, 非字面量)
//    跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c / V6.125 P1 / V6.126 P2-9/10/12 i18n 收口同 pattern
//    0 业务逻辑改动
//  V6.143 (UI refactor 6/?, V6.133 后续可选执行): toolbar 6 section (selectionSection / filterSection /
//    layoutSection / importSection / moreMenuSection / progressSection) → 抽 4 file (SelectionToolbar /
//    FilterToolbar / LayoutToolbar / ImportToolbar). MainSplitView 留 toolbarContent (主, L154-323) + body + helpers.
//    section funcs 改 internal (跨 file 可见, toolbarContent 调用 6 个 section, 跟 V6.142 attach* 3 funcs 同 pattern)
//    1011 → 483 行 (-528, -52%), 4 file 新增 553 行 (含 header + import + extension), 净 -528 LOC (跟 V6.142 净 -255 同方向)
//    0 业务代码改动, 0 视觉/行为变化, 跟 V6.128 / V6.141 / V6.142 范式完全一致
//
//  V6.96.35.1 (阶段 3 视图与窗口重构 P0-2, sidebar 列宽持久化): 接通 @AppStorage(UserDefaultsKeys.sidebarColumnWidth) 到
//   NavigationSplitView.columnWidth(ideal:), 启动恢复用户上次 saved 列宽
//   bug: 当前 L256 .navigationSplitViewColumnWidth(min: 160, ideal: 220, max: 320) 写死 ideal 220
//     - UserSettings.swift L152 sidebarColumnWidth: Double = 220 (didSet 写 UserDefaults) 已经存在
//     - ContentViewModel.swift L131 sidebarColumnWidth: CGFloat computed 绑 settings 也已经存在
//     - UserDefaultsKeys.sidebarColumnWidth 已经定义
//     - 唯一缺: MainSplitView 没用上 → plumbing 完整, 只缺接通
//   现象: 用户拖 sidebar 列宽到 280, 重启 app → NavigationSplitView 用 220 (写死) → 用户拖过的列宽丢失
//     - Photos 真版 (macOS Sonoma+): NSSplitView autosave 内部持久化, 重启保留拖过的列宽
//     - SwiftUI NavigationSplitView (macOS 14) 不暴露 column width binding API
//   改: 加 @AppStorage(UserDefaultsKeys.sidebarColumnWidth) private var sidebarColumnWidth: Double = 220
//     - 跟 V6.95.17 floatingToolbar / V6.96.15 showSidebar 同 pattern (@AppStorage 直接读 UserDefaults, 0 ContentViewModel 依赖)
//     - .navigationSplitViewColumnWidth(min: 160, ideal: sidebarColumnWidth, max: 320) 改 ideal: sidebarColumnWidth
//     - 启动时 AppStorage 读 stored value (上次 saved) → NavigationSplitView 用这个 ideal
//     - UserDefaults 写入路径: @AppStorage 自写 (在 init didSet)
//   限制 (v1, 已知): 用户运行时拖动 column width 暂不写回 UserDefaults
//     - macOS 14 NavigationSplitView 不暴露 column width binding API
//     - Photos 真版用 NSSplitView autosaveName 内部机制, SwiftUI 没暴露
//     - v1 行为: 启动恢复上次 saved 列宽 (本 patch 价值), 本次 session 拖动 in-memory 改 (不持久化)
//     - v2 路径 (未来): GeometryReader 包裹 sidebar + PreferenceKey 报 width + onChange 写 AppStorage
//       OR 等 macOS 16 NavigationSplitView 暴露 column width binding
//   价值: 用户拖到 280 + 在 Settings 显式 save (e.g. View 菜单 "Reset Sidebar to 220" 写 220) → 跨 launch 保留
//     当前 v1 写回路径: 通过 Settings (UserSettings 字段) → 间接通过 @AppStorage 同 key 双向同步
//     直接拖动不写回, 但 saved → drag → close → reopen 还是 lost (v2 修)
//   视觉: 0 变化 (启动列宽按 stored 220 默认, 跟之前一样)
//   0 业务代码改动 (sidebar closure 0 改, center closure 0 改, init 0 改)
//   0 风险 (plumbing 全备, 跟 V6.95.17 floatingToolbar 范式一致, UserDefaults key 已存在)
//   验证: 启动列宽按 UserDefaults stored value; UserSettings sidebarColumnWidth 写入 → @AppStorage 响应 → 下次启动 NavigationSplitView 用新 ideal
//
//  V6.154 (UI refactor 10/?): 修 V6.143 抽 6 toolbar section 到 4 file 漏改 access control
//   4 个 private member 被 extension 跨 file 访问 (跟 V6.152 DetailView.formatDate 同根因 — 抽 file 漏 cross-file 依赖)
//   - @State showingFilter (L85) → internal — FilterToolbar L18/31/46/60/61 调
//   - @State showingSortPopover (L88) → internal — FilterToolbar L71/77/81/84 调
//   - @State favTick (L79) → internal — ImportToolbar L59/67 调
//   - func sortFieldRow (L443) → internal — FilterToolbar L107/121/135 调
//   0 业务代码改动, 0 视觉/行为变化
//  V6.153 (UI refactor 9/?): 加 `import SwiftUI` 修 Xcode "Cannot find type 'View' in scope" L20:31 +
//    "Unknown attribute 'Binding'" L24:6 编译错
//    V6.143 抽 6 section → 4 file 时漏 import, 跟 V6.150 ContentView+Sheets.swift / RatingStarsView /
//    V6.150 DetailView.swift 修 access 同 pattern (抽 file 时漏 cross-file 依赖)
//    0 业务代码改动
//
//  MainSplitView.swift — 主 split view, 工具栏 (后/前/导出/删除/预览/筛选/排序/缩略图/分享/收藏/导入) + sidebar 切换
//    V6.105 起由 ContentView 拆出, 998 行, V6.126 后 1011 行, V6.143 抽 6 section 后 483 行
//

import SwiftUI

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
    // V6.96.35.1 (阶段 3 视图与窗口重构 P0-2, sidebar 列宽持久化): @AppStorage 直接读 UserDefaults
    //   跟 @AppStorage(UserDefaultsKeys.floatingToolbar) + @AppStorage(UserDefaultsKeys.showSidebar) 同 pattern
    //   跟 ContentViewModel.swift L131 sidebarColumnWidth (computed 绑 settings) 共享同一 UserDefaults key
    //   Settings 改 sidebarColumnWidth (V5.59-2 引入, V6.95.1 audit C22 集中 key) → UserDefaults 写入 → 这里响应 → NavigationSplitView 用新 ideal
    //   当前 v1 限制: 拖动 column width 不写回 (macOS 14 NavigationSplitView 不暴露 binding API)
    //   v2 路径: GeometryReader 包裹 sidebar + PreferenceKey 报 width + onChange 写 AppStorage
    @AppStorage(UserDefaultsKeys.sidebarColumnWidth) private var sidebarColumnWidth: Double = 220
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
    // V6.96.33.2 (P5+1 hotfix #24.2): private -> internal — Navigation extension 跨 file 调 (V6.154 修 favTick 时漏)
    //   MainSplitView+Navigation.swift L62/70/84/92 4 处调 navTick (back/forward button bounce trigger)
    //   之前 private: SwiftUI 跨 file extension 访问报 'inaccessible due to private protection level' 编译错
    //   修: 跟 V6.154 修 favTick 范式一致 (line 87 注释 V6.154: private -> internal)
    @State var navTick: Int = 0
    // V6.96.31 (P2-15 polish): favTick — 跟踪 favorite toggle 次数
    //   favorite button 有 toggle 语义 (心形 outline ↔ fill), 但 V6.96.10 toolbar 极简不画 fill
    //   改: 用 favTick 累加作为 symbolEffect trigger, 跟 navTick 同模式
    //   分享 button 1-shot action, 走 .nonRepeating 首次 bounce (V6.96.26 同模式)
    // V6.154: private → internal — ImportToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var favTick: Int = 0
    // V6.96.32 (P2-16 polish): importTick — 跟踪 importProgress 0/非0 边界次数
    //   importProgress 0→>0 (导入开始) / >0→0 (导入完成) 触发 tick += 1
    //   双 Button (.nonRepeating) bounce 视觉锤 — 开始/完成都给用户即时反馈
    //   跟 navTick / favTick 同模式
    // V6.96.33.2 (P5+1 hotfix #24.2 follow-up): private -> internal — 预防未来跨 file extension 调 (跟 navTick 同 pattern)
    //   当前 ImportToolbar/其他 extension 还未调 importTick, 但 V6.96.32 设计文档写明是 symbolEffect trigger
    //   提前改 internal 避免未来抽 file 翻车 (V6.143 / V6.154 修 access 的 2 次教训)
    @State var importTick: Int = 0
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var showingFilter = false
    // V6.95.3 (visual V-1.1): colorScheme 注入 — popover row 选中态走 Surface.selected(for:)
    @Environment(\.colorScheme) private var colorScheme
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var showingSortPopover = false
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
        // V6.96.x.1 (UI refactor 12/?): navigation 段抽 MainSplitView+Navigation.swift
        //   原 3 ToolbarItem (sidebar toggle + back/forward HStack + nav→selection Divider)
        //   合并成 1 个 navigationSection() 调用 — 顶层 items 从 13 降到 2
        navigationSection()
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
                // V6.96.35.1 (阶段 3 视图与窗口重构 P0-2): NavigationSplitView ideal 列宽走 @AppStorage 读 UserDefaults
                //   之前 V6.96.15: 写死 ideal: 220, 拖过的列宽重启丢失
                //   现在: ideal: sidebarColumnWidth (@AppStorage 绑 UserDefaults 同一个 key)
                //   - 启动: AppStorage 读 stored value (default 220) → NavigationSplitView 用这个 ideal
                //   - UserSettings.swift L152 sidebarColumnWidth didSet 写 UserDefaults → @AppStorage 响应 → 跨 launch 保留
                //   v1 限制: 用户运行时拖动不写回 (macOS 14 NavigationSplitView 不暴露 binding API)
                //   Photos 真版走 NSSplitView autosaveName 内部机制, SwiftUI 14 没暴露 → v1 妥协
                .navigationSplitViewColumnWidth(min: 160, ideal: sidebarColumnWidth, max: 320)
                .background(
                    // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): GeometryReader 测 sidebar 实际渲染宽度
                    //   macOS 14 SwiftUI NavigationSplitView 不暴露 column width binding API (跟 V6.96.35.1 注释同根)
                    //   范式: Color.clear + GeometryReader 测 frame + PreferenceKey 报 width (Photos 真版 NSSplitView autosaveName 替代)
                    //   0 视觉变化: Color.clear 不渲染, background 不影响 sidebar layout (测的是 sidebar 实际 frame, 不影响 sidebar 内部)
                    //   0 性能开销: GeometryReader 在 .background 嵌套, SwiftUI 内部 lazy, 拖动时 ~60Hz 触发 onPreferenceChange
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: SidebarWidthKey.self, value: geo.size.width)
                    }
                )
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
        // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): onPreferenceChange 监听 sidebar 实际 width
        //   拖动 column width → sidebar 实际 width 变 → PreferenceKey 报新值 → 这里写 @AppStorage → UserDefaults
        //   启动恢复走 v1 (V6.96.35.1): @AppStorage 读 stored value → NavigationSplitView 用这个 ideal
        //   0 视觉变化: 写回是后台动作, drag 跟 v1 视觉一致
        //   debounce 4pt 阈值: 用户拖动每 1pt 写一次 UserDefaults 太频繁, 4pt 阈值 + min/max 限内才写
        .onPreferenceChange(SidebarWidthKey.self) { width in
            // 1. 合理性检查: width 必须在 min/max 范围内 (160-320)
            //   异常值 (sidebar 折叠时 width=0) 不写, 避免 UserDefaults 污染
            guard width >= 160, width <= 320 else { return }
            // 2. debounce: 4pt 阈值才写, 避免拖动期间每帧写 UserDefaults
            //   220 default → 拖到 280 → 5 次写 (224, 232, ..., 280)
            //   4pt 阈值: 220 default → 拖到 280 → 15 次写 (224, 228, ..., 280)
            //   Photos 真版 NSSplitView autosaveName 内部也是 1Hz 写
            guard abs(width - sidebarColumnWidth) >= 4 else { return }
            sidebarColumnWidth = Double(width)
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
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    func sortFieldRow(icon: String, name: String, isActive: Bool, direction: String?) -> some View {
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

// V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): SidebarWidthKey PreferenceKey
//   v1 (V6.96.35.1) 已实现启动恢复 UserDefaults saved 列宽, 但运行时拖动不写回 (macOS 14 NavigationSplitView 不暴露 column width binding API)
//   v2 路径 (V6.96.35.1.1 实现): GeometryReader 包裹 sidebar 测实际渲染宽度 + PreferenceKey 报 width + onPreferenceChange 写 @AppStorage → UserDefaults
//   范式: macOS Photos.app NSSplitView autosaveName 内部机制, SwiftUI 14+ 没暴露 → 用 PreferenceKey 间接实现
//   0 视觉变化 (写回是后台动作, 视觉 drag 跟 v1 一致)
//   0 调用方变化 (sidebar content 0 改, NavigationSplitView 配置 0 改)
private struct SidebarWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 220
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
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
