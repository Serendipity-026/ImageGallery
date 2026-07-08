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
//   改: 加 @AppStorage(UserDefaultsKeys.sidebarColumnWidth) var sidebarColumnWidth: Double = 220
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
    // V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 大图模式 toolbar 注入
    //   immersiveBinding: 跟 caller ContentView model.grid.immersivePhotoID 同步
    //     切换 toolbar content (grid / immersive)
    //   immersiveActions: 大图模式 5 个 button 闭包
    @Binding var immersiveBinding: UUID?
    let immersiveActions: ImmersiveToolbarActions
    
    @Binding var searchText: String
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var thumbnailSize: Double
    @Binding var filterState: FilterState
    // V6.446 (P2 polish, 2026-07-05): toolbar 评分 chip 数据源 — 「≥N★」一键过滤
    //   跟 V6.442 sidebarSelection chip 不同源 — filterState.minRating 走 FilterState struct
    //   chip 互斥 toggle: 6 chip (any/≥1/≥2/≥3/≥4/≥5★), 点 → filterState.minRating = n
    //   active 判定: chipN == filterState.minRating
    //   ContentView 透传 $model.filterState.minRating — 跟 filterState 同一 binding 拆分整数
    @Binding var selectionEmpty: Bool
    @Binding var selectionSingle: Bool
    @Binding var importProgress: Double
    @Binding var recentSearches: [String]
    // V6.459.9 (Photos 真版重复图, 2026-07-07): toolbar 显示 Merge button 的开关
    //   caller ContentView+MainSplitPane 传 model.grid.filterDuplicates (跟 currentSidebarSelection 同步)
    //   重复图模式 (sidebar 选 .duplicates): toolbar 多 1 个 Merge button
    //   其它模式: 不显示, 跟 V6.166.31 删 onBack/onForward 范式一致 (toolbar 精简)
    @Binding var isInDuplicatesMode: Bool
    // V6.74.4: onSearchSubmit 闭包 — 用户回车时调, ContentView 注入 { model.grid.recordRecentSearch($0) }
    let onSearchSubmit: (String) -> Void
    // V6.409.1 (bug fix, 2026-07-05): V6.317 删 allFolders/allTags dead 字段后, 漏改 1 个实际 reader
    //   PhotoToolbarFilter.swift:93 FilterPanelView(filterState:, folders: allFolders, tags: allTags, ...)
    //   编译报 "Cannot find 'allFolders' / 'allTags' in scope" (V6.317 之后 dead 引用复活)
    //   范式: 跟 V6.317 删 dead 一致, 但这次加回是 active — filter popover 真用
    //   行为: 0 业务变化 (只是恢复死代码路径, 让 filter popover 重新可用)
    //   备选: 删 filter popover 走 unified NSPopover 入口, 但行为变更风险大 (本次选最小变更路径)
    let folders: [Folder]
    let tags: [Tag]
    // V6.95.17 (V-5 hotfix 收尾): 删 floatingToolbar init 参数
    //   之前 V6.95.12 加 init 参数 + V6.95.16.2~9 连续 8 个 hotfix 都修不好
    //   改: MainSplitView 内部用 @AppStorage 直接读 UserDefaults (跟其他 .floating toolbar 联动方式一致)
    //   ContentView 不传参数, 完全解耦, 避免 init 调用链再翻车
    //   SettingsView 切 toggle → UserDefaults 写入 → @AppStorage 响应 → MainSplitView.floatingToolbar 自动更新
    // V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — false 系统默认, true 玻璃浮岛
    @AppStorage(UserDefaultsKeys.floatingToolbar) var floatingToolbar: Bool = false
    // V6.96.15 (P0-1): sidebar 显隐 — @AppStorage 直接读 UserDefaults
    //   跟 @AppStorage(UserDefaultsKeys.floatingToolbar) 同 pattern
    //   跟 ContentView 的 Bindable(model.settings).showSidebar 共享同一 UserDefaults key
    //   ContentView 改 settings.showSidebar → UserDefaults 写入 → 这里响应 → toolbar button 状态同步
    @AppStorage(UserDefaultsKeys.showSidebar) var showSidebar: Bool = true
    // V6.96.35.1 (阶段 3 视图与窗口重构 P0-2, sidebar 列宽持久化): @AppStorage 直接读 UserDefaults
    //   跟 @AppStorage(UserDefaultsKeys.floatingToolbar) + @AppStorage(UserDefaultsKeys.showSidebar) 同 pattern
    //   跟 ContentViewModel.swift L131 sidebarColumnWidth (computed 绑 settings) 共享同一 UserDefaults key
    //   Settings 改 sidebarColumnWidth (V5.59-2 引入, V6.95.1 audit C22 集中 key) → UserDefaults 写入 → 这里响应 → NavigationSplitView 用新 ideal
    //   当前 v1 限制: 拖动 column width 不写回 (macOS 14 NavigationSplitView 不暴露 binding API)
    //   v2 路径: GeometryReader 包裹 sidebar + PreferenceKey 报 width + onChange 写 AppStorage
    @AppStorage(UserDefaultsKeys.sidebarColumnWidth) var sidebarColumnWidth: Double = 220
    // V6.96.15 (P0-1): NavigationSplitView 双向 column visibility
    //   @AppStorage 不能直接作 NavigationSplitView(columnVisibility:) 参数 (需要 Binding<NavigationSplitViewVisibility>)
    //   @State 走 .onChange 跟 @AppStorage 双向同步
    //   改 showSidebar (toolbar button) → @State 改 → NavigationSplitView 自动收起
    //   NavigationSplitView 内部改 (用户拖动关闭) → @State 改 → @AppStorage 同步写回
    // V6.241 A.18 hotfix: private → internal (默认) — MainSplitView+Body.swift L29 跨 file 调
    //   V6.169.15 / V6.236 / V6.237 范式续
    @State var sidebarColumnVisibility: NavigationSplitViewVisibility = .all
    // V6.96.31 (P2-15 polish): favTick — 跟踪 favorite toggle 次数
    //   favorite button 有 toggle 语义 (心形 outline ↔ fill), 但 V6.96.10 toolbar 极简不画 fill
    //   改: 用 favTick 累加作为 symbolEffect trigger, 跟同 file 其他 tick 字段同模式
    //   分享 button 1-shot action, 走 .nonRepeating 首次 bounce (V6.96.26 同模式)
    // V6.154: private → internal — ImportToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var favTick: Int = 0
    // V6.96.32 (P2-16 polish): importTick — 跟踪 importProgress 0/非0 边界次数
    //   importProgress 0→>0 (导入开始) / >0→0 (导入完成) 触发 tick += 1
    //   双 Button (.nonRepeating) bounce 视觉锤 — 开始/完成都给用户即时反馈
    //   跟同 file 其他 tick 字段同模式
    // V6.96.33.2 (P5+1 hotfix #24.2 follow-up): private -> internal — 预防未来跨 file extension 调
    //   当前 ImportToolbar/其他 extension 还未调 importTick, 但 V6.96.32 设计文档写明是 symbolEffect trigger
    //   提前改 internal 避免未来抽 file 翻车 (V6.143 / V6.154 修 access 的 2 次教训)
    @State var importTick: Int = 0
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var showingFilter = false
    // V6.95.3 (visual V-1.1): colorScheme 注入 — popover row 选中态走 Surface.selected(for:)
    // V6.169.15: private -> internal — +SortField.swift L36 Surface.selected(for: colorScheme) 跨 file 调
    @Environment(\.colorScheme) var colorScheme
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    @State var showingSortPopover = false
    // V6.466 (P0 toolbar crash fix, 2026-07-09): toolbarReady — 延迟挂 toolbar 到 .onAppear 下个 runloop
    //   V6.461 ~ V6.465 4 次连续修 (.searchable 移除 / restorationBehavior.disabled /
    //     immersive-grid 切换禁用 / .toolbarRole(.editor) 删) 都没解决 duplicate toolbar item crash
    //   root cause: SwiftUI AppKitToolbarStrategy.update_ 在窗口 first-show layout cascade 期间
    //     被触发 2 次, 第二次 insert 时 NSToolbar 已有同 ID item → _insertNewItemWithItemIdentifier assertion
    //   修法: toolbar 挂载延后到 .onAppear 之后下个 runloop, layout cascade 结束 + view tree 稳定后再 emit ToolbarContent
    //     SwiftUI 第一次求值 .toolbar { } 时 NSToolbar 是空的, 没有 duplicate
    //   行为: toolbar 出现延迟 ~1 runloop tick (~几 ms), 用户感知不到
    //   风险: 极低 — 只是延迟挂载, 不改 toolbar 内容
    //   范式: 跟 SwiftUI 14+ 推荐 .toolbar { } 立即挂载 + scene 渲染稳定后 view tree 自动 invalidation 不同
    //     — 这里是因为 macOS 26 SwiftUI 内部 duplicate insert bug, 必须延后挂载绕开
    @State var toolbarReady = false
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
        importProgress: Binding<Double> = .constant(0),
        recentSearches: Binding<[String]> = .constant([]),
        isInDuplicatesMode: Binding<Bool> = .constant(false),
        onSearchSubmit: @escaping (String) -> Void = { _ in },
        // V6.409.1: V6.317 删的 2 个 init 参数加回 (active: filter popover FilterPanelView 用)
        //   caller ContentView+MainSplitPane 透传 ContentView @Query folders/allTags
        //   默认空数组: 跟其他 binding 默认值同范式, Preview 场景不传也能编译
        folders: [Folder] = [],
        tags: [Tag] = [],
        // V6.95.17: 删 floatingToolbar init 参数 (改 @AppStorage 内部读)
        // V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 加 2 个 init 参数
        //   immersiveBinding: 跟 caller model.grid.immersivePhotoID 同步 — toolbar 切换 grid/immersive
        //   immersiveActions: 大图模式 5 个 button 闭包
        //   默认值: nil + 空 action (Preview 场景不传也能编译, 跟其他 binding 默认 .constant 范式一致)
        immersiveBinding: Binding<UUID?> = .constant(nil),
        immersiveActions: ImmersiveToolbarActions = .empty,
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
        self._isInDuplicatesMode = isInDuplicatesMode
        self.onSearchSubmit = onSearchSubmit
        // V6.409.1: V6.317 删的 2 个赋值加回 (跟 init param 加回同步)
        self.folders = folders
        self.tags = tags
        // V6.95.17: 删 self.floatingToolbar = floatingToolbar (改 @AppStorage 内部读)
        self._isDropTargeted = isDropTargeted
        self._isBoxSelecting = isBoxSelecting
        self.onDrop = onDrop
        self._immersiveBinding = immersiveBinding
        self.immersiveActions = immersiveActions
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
    var body: some View { bodyContent }
}
