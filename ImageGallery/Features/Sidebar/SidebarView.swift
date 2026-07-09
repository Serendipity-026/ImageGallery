//
//  SidebarView.swift
//  ImageGallery
//
//  左侧导航栏。V3.5.8 精修：Photos.app + Finder 混合风格。
//
//  改动（V3.5.8 侧栏精修）：
//  - 自定义 row 样式：hover 浅背景 + 选中 accent 圆角
//  - section header：粗体 + secondary 色 + 大写感
//  - item 计数：caption + tertiary 色
//  - 隐藏 List 默认分隔线（更干净）
//  - 隐藏 List 默认背景（用 Surface 统一）
//
//  保留：
//  - List 原生 selection 管理（@Binding）
//  - List 原生 drag & drop（onDrop）
//  - List 原生 keyboard nav（⌘1-9）
//  - List 原生 context menu
//
//  V3.6.52: 重构选中状态——`@Binding var selectedIDs: Set<UUID>` 改为
//  `@Binding var selection: SelectionState`，与 ContentView 单一真相源对齐
//

//
//  V6.115 (R-15b follow-up): 抽 2 sub-struct 到独立 file
//    - SidebarSectionHeader (48 行) -> SidebarSectionHeader.swift
//    - SidebarFooterButton (38 行) -> SidebarFooterButton.swift
//  抽完后 SidebarView.swift 781 → 695 行, sub-struct 单独 file 利于 preview + 测试
//  access control: 已是 internal, 0 改动
//
//  V6.125 (R-13 a11y P1): 加 1 整体 a11y landmark
//    .accessibilityElement(children: .contain) + .accessibilityLabel + .accessibilityValue (展开数量) + .isHeader
//    5 个 @AppStorage section 展开状态算 N/5 展开, 动态 value
//    跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c 整体 landmark 同 pattern
//    0 业务逻辑改动
//
import SwiftUI
import SwiftData
import os  // Logger.app / .imageIO / .importer 集中化 (V6.95.1 C23)

struct SidebarView: View {
    // V6.95.10 (V-4 P2 T12): sidebar 拖拽排序 — 排序主键改 order, createdAt 兜底
    //   之前 [order: .forward] createdAt — 新 order 字段加后, 旧数据全 0 时会按 createdAt 升序
    //   改成 [SortDescriptor(\Folder.order), SortDescriptor(\Folder.createdAt)] 双键
    //   跟 SmartFolder.querySortDescriptors 命名一致
    // V6.408: 删 3 @Query (folders/tags/smartFolders) 改用 model.grid cache
    //   ContentView 4 @Query 是 source of truth, 推 model.grid.{folders,allTags,smartFoldersCache}
    //   SidebarView @Bindable var model: ContentViewModel 已存在 (L83), 直接读
    //   收益: 少 3 个 SwiftData @Query 触发 + 少 3 次 .onChange 推送
    var folders: [Folder] { model.grid.folders }
    var tags: [Tag] { model.grid.allTags }
    var smartFolders: [SmartFolder] { model.grid.smartFoldersCache }
    // V6.458.1 (P0 bug fix, 2026-07-06): 删 V6.428 残留的 @Query allPhotos
    //   V6.428 反转 V6.210 加 @Query 试图修 SidebarView 拿不到 photo 的问题, 但:
    //     1) 全项目 grep 验证: SidebarView 内部 0 处使用 allPhotos (libraryStats 走 model.grid.libraryStats)
    //     2) @Query 触发 SwiftUI body invalidation, 每次 photo 增删/导入都重渲 SidebarView, 浪费
    //     3) @Query 不带 propertiesToFetch, 跟 ContentView 的 propertiesToFetch [Photo.fileHash] 等优化不对称
    //   修法: 删 @Query allPhotos — SidebarView 不需要直接读 Photo, libraryStats 已是 snapshot
    //   行为 0 变化: SidebarView 0 处引用 allPhotos, 删除前后行为完全等价

    // SwiftData 上下文
    @Environment(\.modelContext) var modelContext

    // V6.10: 拖到 folder 注册 undo (跟 batchMove 模式一致)
    //   nil = 不注册 (测试 seam + 早期 init 容错 + Preview 兼容)
    //   V6.10.1: 去掉 = nil 默认值——显式 init 里必须初始化, 不然 immutable 双初始化
    let undoManager: ImageGalleryUndoManager?

    // V6.10: 显式 init——synthesized memberwise init 在 @Query / @Environment 存在时
    //   行为不一致, 不接受 `undoManager` 参数。显式列出 4 个 @Binding + undoManager
    //   P4.1.1: 加 `model` 参数 (智能文件夹创建 sheet 触发需要)
    init(
        selection: Binding<SidebarSelection?>,
        photoSelection: Binding<SelectionState>,
        thumbnailSize: Binding<CGFloat>,
        sortOption: Binding<SortOption>,
        model: ContentViewModel,
        undoManager: ImageGalleryUndoManager? = nil
    ) {
        self._selection = selection
        self._photoSelection = photoSelection
        self._thumbnailSize = thumbnailSize
        self._sortOption = sortOption
        self.model = model
        self.undoManager = undoManager
    }

    // P4.1.1: 智能文件夹创建入口 — model.pendingSmartFolderFilter / showingNewSmartFolderSheet
    @Bindable var model: ContentViewModel

    // 选中项（双向绑定）
    @Binding var selection: SidebarSelection?

    // V3.6.52: 多选集合 (selectedIDs: Set<UUID>) 合并为 SelectionState 绑定
    //   命名冲突：与上面的 sidebar selection 同名；本 binding 命名改 photoSelection
    @Binding var photoSelection: SelectionState

    // V4.1.0f: showSidebar binding 移除（hide 按钮完全搬回主工具栏）

    // V4.0.0.6: 缩放（搬到侧栏顶部，与主工具栏解耦）
    @Binding var thumbnailSize: CGFloat

    // V4.0.0.6: 排序（搬到侧栏顶部）
    @Binding var sortOption: SortOption

    // V4.36.6: 侧栏 section 折叠状态（绑定到 header 和 content）
    //   旧版 SidebarSectionHeader (V6.61 删) 用 storageKey 自管 UserDefaults, 但 Section content 永远显示
    //   新版 @AppStorage 在 SidebarView 持有, 共享给 header (chevron) + content (if 包裹)
    //   关键: 同一个 binding 让点击 header 真正控制 content 可见性
    // 2026-06-29 (B1-B6 改造 V6.95.50): 5 段 → 3 段扁平化
    //   删 isLibraryExpanded (我的图馆 段消失)
    //   加 isMoreExpanded (更多项目 段: 待整理/重复图/最近7天/大图/最近删除)
    //   加 isAlbumsExpanded (相簿 段: 智能文件夹 + 我的文件夹)
    @AppStorage("sidebar.section.more") var isMoreExpanded: Bool = true
    @AppStorage("sidebar.section.albums") var isAlbumsExpanded: Bool = true
    @AppStorage("sidebar.section.smartFolders") var isSmartFoldersExpanded: Bool = false
    @AppStorage("sidebar.section.folders") var isFoldersExpanded: Bool = false
    @AppStorage("sidebar.section.tags") var isTagsExpanded: Bool = false

    // 弹窗控制
    // V6.11: newName 拆 newFolderName + newTagName——之前 2 alert 共享 @State
    //   取消后再开旧值会残留, placeholder 不一致
    @State var showingNewFolderAlert = false
    @State var showingNewTagAlert = false
    // V6.169.19: private -> internal — +CRUD 跨 file 调 (V6.169.18 漏扫 @State 字段)
    @State var newFolderName = ""
    @State var newTagName = ""

    // 拖拽目标高亮
    // V6.236 A.13 hotfix: private → internal (默认) — SidebarView+DropHandlers / +Rows 跨 file extension 访问
    //   V6.215-220 抽 file 时漏扫 +Environment/+State 跨 file 引用, 跟 V6.169.19 / V6.215-220 同根因同修法
    @State var dropTargetFolderID: UUID?
    // V3.6.12: 拖到 trash 行的高亮状态
    @State var isTrashDropTargeted: Bool = false

    // ─── 计算重复图数量 + 各 section 计数 (V6.19.2 P0 #11: 单遍 O(n)) ───
    // 之前 libraryCounts tuple computed 5 遍 O(n) + duplicateCount 2-3 遍 = 7-8 遍
    // 现在 PhotoStatsSnapshot 2 遍 O(n) (1 遍累加 + 1 遍算 duplicate)
    // V6.95.10 (V-4 P2 T12): 一次性回填 guard — 旧数据 order 全 0
    //   SwiftData lightweight migration 加 order: Int = 0 字段, 旧数据全 0
    //   首次启动回填一次 (按 createdAt 顺序赋值 0, 1, 2...), 后续不再触发
    //   注: macOS EditMode 不可用 (iOS-only API, 跟 listSectionSpacing 同源)
    //   改用 List .onMove 直接挂载, macOS 14+ List 自动响应 trackpad 拖动
    @State var didBackfillSortOrder = false

    // V6.20.0 (code audit fix #6): 走 ContentViewModel.libraryStats 缓存 (count invalidation)
    //   之前每次 body 重渲重算 — @Query 任何 write 触发整库 2 遍 O(n) 扫描
    //   现在模型层缓存, count 不变复用 cache; count 变触发失效重算
    // V6.28: libraryStats 在 model.grid
     var libraryStats: PhotoStatsSnapshot { model.grid.libraryStats }
    // V6.95.3 (visual V-1.1): colorScheme 注入 — folder drop target 走 Surface.dropTarget(for:)
    // V6.236 A.13 hotfix: private → internal (默认) — folderDropHighlight 在 SidebarView+DropHandlers 跨 file 访问
    @Environment(\.colorScheme) var colorScheme
    var body: some View { bodyContent }
    /// V4.1.0f 移除：sidebarTopBar 整个组件删除（hide 按钮回到主工具栏）
    ///   之前 V4.1.0e 留的 sidebarTopBar 已经完全空（只有 Spacer + hide）——彻底删除
    ///   侧栏顶部不再有 30pt 高的"假控制面板"

    /// V3.5.15: 纯导航侧栏，搜索在工具栏（V3.5.14 的侧栏顶部搜索框已移除）
    /// V4.0.0.5: 把原 body 内的 List 抽到独立 var，让 sidebarTopBar + sidebarContent 组装
}
