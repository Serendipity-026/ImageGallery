//
//  PhotoGridView.swift
//  ImageGallery
//
//  中间主显示区。展示图片网格, 支持:
//  - 按文件夹/标签/收藏/待整理/重复图 筛选
//  - 按文件名/标签名/笔记搜索
//  - 瀑布流布局: 每张图按原始宽高比显示
//  - 删除图片 (右键 / 选中后 Delete 键)
//  - 多选: 单击/⌘+点击/⇧+点击/⌘+A
//
//  V6.122 (R-13 a11y P0-a): 整体加 a11y landmark
//    VoiceOver 用户进入 grid 时能听到 "图片网格, 显示 N 张照片" 1 次
//    用 .accessibilityElement(children: .contain) 保留 child focus (cell 单独朗读)
//    + .accessibilityAddTraits(.isHeader) 标记 grid 为 page-level 标识
//    0 业务逻辑改动
//
//  V3.6.52: 重构选中状态——3 Binding 合并为 1 Binding<SelectionState>
//  V6.95.16 (V-5 T9): Date section 段头点击折叠 — Photos Days 视图范式
//    - DateSectionHeader 加 isCollapsed + chevron + onTapGesture (整行可点)
//    - PhotoGridView 持有 collapsedGroups Set, 折叠段跳过 masonryRowsView
//    - 折叠/展开用 .transition(.opacity.combined(with: .scale(scale: 0.98)))
//    - session 状态, 不持久化 (跟 Photos Days 视图行为一致)
//  V5.29: 拆出 4 个 view (PhotoGridEmptyState/LoadingState/RowView/LayoutView)
//    - 838 行 → ~250 行 (仅保留调度 + 状态管理)
//    - layout 算法用 GridLayout.computeRows (model 层, 纯函数)
//    - cell 渲染用 PhotoRowView (单行, 接收 GridRow)
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

struct PhotoGridView: View {
    // SwiftData
    @Environment(\.modelContext) private var modelContext
    // V6.409: 删 3 @Query (allPhotos/folders/allTags) 改用 model.grid cache
    //   ContentView 4 @Query 是 source of truth, 推 model.grid.{allPhotos,folders,allTags}
    //   新增 @Bindable var model: ContentViewModel (init param, 由 PhotoGridPane 传入)
    //   收益: 少 3 个 SwiftData @Query 触发 + 少 3 次 .onChange 推送
    @Bindable var model: ContentViewModel
    // V6.428 (bug fix, 2026-07-05): 反转 V6.409, 持 @Query 直接读 SwiftData
    //   之前 V6.409: var allPhotos: [Photo] { model.grid.allPhotos } — 走 model.grid 间接
    //   根因: model.grid.allPhotos 是 @ObservationIgnored, ContentView body 通过参数传 allPhotos
    //         到 extension, SwiftUI property wrapper @Query 依赖追踪推断 'bodyContent 不依赖 allPhotos'
    //         → ContentView body 永不被 invalidation → @Query 永远 []. PhotoGridView 拿不到数据
    //   修法: 自己持 @Query, 不依赖 model.grid 间接. SwiftUI 直接追踪 @Query 状态
    //   性能: 多 1 个 @Query (fetch 3033 张 <10ms), 数据流修复优先
    @Query(sort: StandardSortDescriptors.photoByImportedDesc) var allPhotos: [Photo]
    // V6.429 (bug fix, 2026-07-05): 同样反转 folders/allTags, 走 @Query 直接读
    //   V6.428 只反转 allPhotos, 漏了 folders/allTags 还在 model.grid 间接
    //   后果: PhotoGridView+Masonry.swift 调 folders/allTags 时拿不到 (model.grid 推送链跟 allPhotos 同问题)
    //   修法: 跟 allPhotos 同模式 — 自己持 @Query
    @Query(sort: StandardSortDescriptors.folderByUserOrder) var folders: [Folder]
    @Query(sort: StandardSortDescriptors.tagByUserOrder) var allTags: [Tag]

    // 视图模式 (启动记忆)
    @AppStorage("viewModeRaw") private var viewModeRaw: String = ViewMode.grid.rawValue
     var viewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        nonmutating set { viewModeRaw = newValue.rawValue }
    }

    // 双向绑定
    // V3.6.52: 3 个绑定合并为 1 个 SelectionState binding——单一真相源
    @Binding var selection: SelectionState
    // V6.17.0: 矩形圈选 state — 移到 PhotoGridView 内部 (cell frames 在 grid-local 坐标,
    //   gesture 跟 cell frames 同一坐标系才能 hit test)
    @Binding var isMarqueeActive: Bool
    @Binding var marqueeRect: CGRect?
    // V6.95.50 (P0-B): 当前 cursor 位置 — badge 跟随
    @Binding var marqueeCursorPoint: CGPoint?

    // 筛选条件
    let folder: Folder?
    let tag: Tag?
    let searchText: String
    // V5.8: 砍 filterFavorites——V5.7 砍 .favorites 侧边栏后 dead
    let filterUnfiled: Bool
    let filterDuplicates: Bool
    let filterRecent7Days: Bool
    let filterLargeFiles: Bool
    // V3.6 NEW: 回收站筛选
    let filterInTrash: Bool
    // V4.36.x: 工具栏筛选按钮 4 维 (透传到 PhotoStats.filtered)
    let selectedFolderIDs: Set<UUID>
    let selectedTagIDs: Set<UUID>
    let selectedShapes: Set<PhotoShape>
    let filterMinRating: Int
    // V4.36.x: 工具栏筛选激活标记 (空态文案感知)
    var isFilterActive: Bool {
        !selectedFolderIDs.isEmpty || !selectedTagIDs.isEmpty
            || !selectedShapes.isEmpty || filterMinRating > 0
    }
    // V3.6.6: 保留时长 (用于缩略图剩余天数 badge)
    let retentionDays: Int
    @Binding var thumbnailSize: CGFloat
    // V5.17: 缩略图布局模式 (3 选项)—— 由 ContentView.layoutMode 透传
    //   决定 MasonryMath 的 uniformWidth / stretchLastRow 二元组
    let layoutMode: ThumbnailLayoutMode
    let sortOption: SortOption

    // V5.60-6: 初始滚动位置 anchor (从 ContentView 传入)
    //   启动 onAppear 读这个值, 设给 @State scrollAnchorID
    //   触发 .scrollPosition(id:) 自动 scrollTo
    let scrollAnchorPhotoID: String?
    // V5.61-1: 滚动位置变化时回调——写回 model.scrollAnchorPhotoID (UserDefaults 持久化)
    //   PhotoGridView 无 model 引用, 通过 closure 透传
    let onScrollAnchorChange: (String) -> Void

    // V6.305 (P0 大重构 — Settings 5 categories 步骤 7): UserSettings 注入
    //   让 cellSpacing/cornerRadius/showFilename/showFavoriteBadge 走 settings 驱动
    //   ContentView 透传 (跟 V6.128 范式 — ContentViewModel 持有 settings, 透传到 grid view)
    let settings: UserSettings

    // 通知父视图
    let onVisiblePhotosChange: ([Photo]) -> Void
    let onImport: () -> Void
    let onBatchDelete: () -> Void
    let onClearMultiSelect: () -> Void
    let onDoubleTap: (Photo) -> Void
    let onShowInfo: (Photo) -> Void
    let onDelete: (Photo) -> Void
    // V4.9.0: 清空所有 filter (searchText + folder + tag + 所有 filter 状态)
    //   用于"无搜索结果"和"空 folder/tag"等空状态次 CTA——"查看全部"
    let onClearFilters: () -> Void
    // V4.9.3: 加载中状态 (导入时 brief 闪烁——主 grid 显示 Shimmer 占位)
    let isImporting: Bool = false
    // 必须在最末尾 (Swift init 顺序要求)
    let onExportComplete: (Int) -> Void
    // V5.39.7 NEW: 重排回调 (customOrder 拖拽重排后调, 触发 recomputePhotos 重算 grid)
    let onReorder: () -> Void
    // V6.22.1 (P2 #2): 旋转回调 — caller (ContentView) 传 model.rotateSelected closure
    let onRotate: (Photo, Bool) -> Void
    let onMarkup: () -> Void

    // ─── 综合筛选 ───
    // V3.6.5: 从 computed property 改为 @State 缓存 + filterSignature 失效
    @State var photos: [Photo] = []  // V6.169.3: 改 internal 跨 +CellFrames 访问
    // V5.39.7: 重排刷新 trigger——拖拽重排后增 UUID, .onChange 触发 recomputePhotos
    //   @Model 对象的 sortOrder 字段已变, 但 @State photos 是引用快照
    //   需 trigger 变更触发 .onChange → recomputePhotos 重 fetch + 重排
    //   此 trigger 必须是 PhotoGridView 内部 @State, 因为 caller (ContentView)
    //   无法直接调 recomputePhotos (private); @State 在同 struct 闭包内可直接改
    // V6.236 A.13 hotfix: private → internal (默认) — PhotoGridView+Masonry.swift 跨 file extension 访问
    //   V6.215-220 抽 file 时漏扫同类型 private 跨 file 引用, 跟 V6.169.19 / V6.215-220 / V6.235 同根因同修法
    @State var reorderRefreshTrigger = UUID()
    // V5.32: 缓存 groupByDate 结果——之前 masonryDateGroupedLayout 每次 body render 都重算
    //   O(n log n) 复杂度 (iterate + bucket + sort groups + sort photos in groups)
    //   1000 张图 × 每次 render 滚动 = 1000+ 次重算, 浪费
    //   改: recomputePhotos() 同步算好, masonryDateGroupedLayout 直接读 cachedDateGroups
    //   仅 sort 是 .importedAt* 时 (masonryDateGroupedLayout 路径) 实际用——非 date sort 不读
    @State var cachedDateGroups: [DateGroup] = []  // V6.169.2: 改 internal 跨 +CellFrames 访问
    // V6.95.16 (V-5 T9): Date section 折叠状态 — Set<DateGroup.id>
    //   折叠的段 ID 集合, parent ForEach 跳过 masonryRowsView (整段隐藏)
    //   session 状态, 不持久化 (Photos Days 视图也只在 session 内保留)
    @State var collapsedGroups: Set<String> = []
    // V6.38.2 (P0 perf): computeCellFrames cache — GeometryReader 内 O(n) 重算避免
    //   之前每次 GeometryReader 求值 (window resize / zoom / sidebar 显隐 / view mode 切换)
    //   都跑 1000+ photos + GridLayout.computeRows + CGRect alloc = ~3000 ops
    //   现在 cache hit: O(1). Invalidation: layout 参数 + photos.count + cachedDateGroups.count 变化
    // V6.96.36: 3 个 cache 字段改 internal — 跨 extension file (PhotoGridView+CellFrames.swift) 访问
    //   跟 V6.96.33.2 navTick/importTick 范式一致
    @State var cachedCellFrames: [CellFrame] = []
    @State var cachedCellFramesKey: Int = 0
    @State var cellFramesCacheValid: Bool = false
    // V5.61-1: 滚动位置——.scrollPosition(id:) 绑定, SwiftUI 自动追踪顶部可见 item
    //   onAppear 初始化为 scrollAnchorPhotoID (从 ContentView 传, 来自 model.UserDefaults)
    //   onChange 自动回调 onScrollAnchorChange 写回 model
    // V6.241 A.18 hotfix: private → internal (默认) — PhotoGridView+FlatLayout.swift L126 + PhotoGridView+DateGroupedLayout.swift L184 跨 file 调
    //   V6.169.15 / V6.236 / V6.237 范式续
    @State var scrollAnchorID: String? = nil
    // V6.95.50 (P1-A): cursor 在 ScrollView viewport 的 y 坐标 — hot zone 检测
    @State var viewportCursorY: CGFloat? = nil
    // V6.P1.6 (Phase 1 框选打磨, 2026-07-07): ScrollView viewport 实际高度 — .onGeometryChange 实测
    //   之前 V6.459.2 hotZoneBottom hardcoded 200 假设 viewport 高度 ≥ 250pt, sidebar 列表 400-800pt 也只是"经验值"
    //   现在: 用 .onGeometryChange(for: CGRect.self) 在 ScrollView 上挂, 把实测 height 写回本字段
    //         handleAutoScrollTick 用 viewportHeight - hotZonePadding 算底热区, 跟 V6.95.50 viewportCursorY (.local space) 同坐标系 → 严格对齐
    //   0 业务逻辑改动: 0 ↔ 0+ ↔ 50 → 50 fallback (上次实测 height); 比之前硬编码 200 更准确
    @State var scrollViewportHeight: CGFloat = 0
    // V6.95.50 (P1-A): 自动滚动 task — isMarqueeActive + cursor 在 hot zone 时启动
    // V6.96.36.1: 改 internal — 跨 extension file (PhotoGridView+AutoScroll.swift) 访问
    //   跟 V6.96.33.2 navTick/importTick 范式一致
    @State var autoScrollTask: Task<Void, Never>? = nil
    @State var gridRefreshTask: Task<Void, Never>? = nil
    // V5.61-1: 防止 onChange 写入 loop——onAppear 初始化后会触发一次, 用 flag 跳过首次
    @State var hasRestoredInitialScroll: Bool = false

    /// 全部 filter inputs 的 hash 签名
    /// 任何一个变化都触发 recomputePhotos (避免 N 个 onChange)
    /// 注意: 只用 allPhotos.count 而非 allPhotos 本身, 避免大数组 hash
     var filterSignature: Int {
        var hasher = Hasher()
        hasher.combine(allPhotos.count)
        hasher.combine(allPhotos.first?.id)  // 引用变化 proxy
        hasher.combine(folder?.id)
        hasher.combine(tag?.id)
        hasher.combine(searchText)
        hasher.combine(sortOption)
        hasher.combine(filterUnfiled)
        hasher.combine(filterDuplicates)
        hasher.combine(filterRecent7Days)
        hasher.combine(filterLargeFiles)
        hasher.combine(filterInTrash)
        // V4.36.x: 工具栏筛选 4 维 (Set 有标准 Hashable; 任一变化触发重算)
        hasher.combine(selectedFolderIDs)
        hasher.combine(selectedTagIDs)
        hasher.combine(selectedShapes)
        hasher.combine(filterMinRating)
        return hasher.finalize()
    }


    // V6.169.19: gridHorizontalPadding 16pt 横向 padding 从 +Body 搬主 file (Swift 禁止 extension stored property)
    let gridHorizontalPadding: CGFloat = 16

    // V6.169.19: private -> internal — +Body 跨 file 调 (V6.169.18 漏 func)
    // access-scan: ignore duplicate_member V6.441 合法 Swift 重载 (0 参数 + 1 参数 [Photo], params 不同非真重复)
    func recomputePhotos() {
        // V6.166.19 (P0 fix, 2026-07-06): source 改回 PhotoGridView 自己的 @Query allPhotos
        //   V6.458 + V6.166.18 chain (init 同步算 initialPhotos + ContentView.body 顶部 push cache
        //                              + 同步 post notification + .onAppear 兜底)
        //   4 重保险仍有时序 race: own @Query 已 fetch 完 3033 但 model.grid.allPhotos 仍 stale []
        //   → .onChange(of: filterSignature) 触发 recomputePhotos 用 model.grid.allPhotos → photos 永远 [],
        //   "打开软件不显示缩略图" 用户实测 fail (P3 audit 报告)
        //   V6.166.19 修法: source 用 own @Query allPhotos — SwiftUI 自己追踪 fetch 完成,
        //                          filterSignature 已含 count, 触发时 own allPhotos 已 fetch 完
        //   跟 V6.166.19 .task(id:) 配套: onAppear 不再跑 recomputePhotos, .task 等 fetch 完成后再算
        recomputePhotos(using: allPhotos)
    }

    /// V6.441 (bug fix, 2026-07-05): 重载接收外部 source 避免依赖 PhotoGridView 自己的 @Query 时机
    ///   跟 V6.169.19 同形态 — func 拆 1 行 + 1 重载, 跟 +Body / +Masonry / +CellFrames 跨 file 调同范式
    // access-scan: ignore duplicate_member V6.441 合法 Swift 重载 (0 参数 + 1 参数 [Photo], params 不同非真重复)
    func recomputePhotos(using source: [Photo]) {
        // V4.36.6: 抽到 PhotoStats.filtered static helper——List/Timeline 视图共用
        photos = PhotoStats.filtered(
            source,
            folder: folder,
            tag: tag,
            searchText: searchText,
            sortOption: sortOption,
            // V5.8: 砍 filterFavorites
            filterUnfiled: filterUnfiled,
            filterDuplicates: filterDuplicates,
            filterRecent7Days: filterRecent7Days,
            filterLargeFiles: filterLargeFiles,
            filterInTrash: filterInTrash,
            selectedFolderIDs: selectedFolderIDs,
            selectedTagIDs: selectedTagIDs,
            selectedShapes: selectedShapes,
            minRating: filterMinRating
        )
        // V5.32: 同步缓存 date groups——避免 body 每 render 重算 O(n log n)
        //   masonryDateGroupedLayout 直接读 cachedDateGroups
        cachedDateGroups = PhotoStats.groupByDate(photos)
    }

    func scheduleGridRefresh(debounceNanoseconds: UInt64 = 20_000_000) {
        gridRefreshTask?.cancel()
        gridRefreshTask = Task { @MainActor in
            if debounceNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: debounceNanoseconds)
                guard !Task.isCancelled else { return }
            }
            recomputePhotos()
            onVisiblePhotosChange(photos)
            gridRefreshTask = nil
        }
    }

    func cancelGridRefresh() {
        gridRefreshTask?.cancel()
        gridRefreshTask = nil
    }

    // 多选模式
    // V3.6.52: 原 isMultiSelect (count > 0) 改名为 hasSelection
    //   与 ContentView 的 isMultiSelect (count > 1) 区分——前者供空状态抑制用,
    //   后者供 DetailPane 切换布局用
     var hasSelection: Bool { selection.hasSelection }

    // V6.166.19 (P0 fix, 2026-07-06): 删 V6.458 自定义 init — 恢复 synthesized memberwise init
    //   V6.458 自定义 init 同步算 initialPhotos + V6.166.18 chain (.onAppear 兜底 + ContentView.body 顶部
    //   同步 push cache + 同步 post notification) 4 重保险仍有时序 race, "打开软件不显示缩略图" 根因未消
    //   V6.166.19 修法: 删整个自定义 init (恢复 synthesized memberwise init), @State 走 declaration 初值
    //                    ([Photo]=[] / cachedDateGroups=[]), .task(id: allPhotos.count) 在 own @Query fetch 完成
    //                    时触发 recomputePhotos (用 own allPhotos 作 source) — 0 race, 真根因消除.
    //   视觉代价: 首帧 photoGrid 显示空状态过渡 (~16ms 被 .task 填 photos=3033 → grid), 跟 macOS Photos.app 真版启动行为相似 (Photos 真版启动也有 brief fade-in).

    // V6.430 + V6.166.19 (2026-07-06): var body 恢复 V6.412 HEAD 风格 — 1-line wrapper { bodyContent }
    //   之前 V6.458 / V6.166.18 在 body 加 `let _ = ...` 试图同步推 cache / 暗示依赖, 是 4 重保险 chain 一部分
    //   V6.166.19 真根因修复: syncGridCache 改为 static method (V6.430 已加), body 1-line 即可
    //   sidebar libraryStats / 大图 firstIndex 等仍走 model.grid (syncGridCache 在 bodyContent 求值时跑)
    var body: some View {
        // V6.430: PhotoGridView 自己持 @Query, body 求值时同步推 model.grid.cache (sidebar 数字依赖)
        let _ = Self.syncGridCache(model: model, allPhotos: allPhotos, folders: folders, allTags: allTags)
        return bodyContent
    }

    /// V6.430 (bug fix, 2026-07-05): 同步推 @Query → model.grid cache helper
    ///   每次 PhotoGridView body 求值时调 (频繁, 但赋值是 O(1) 引用复制)
    ///   关键: 必须有 'let _ = Self.syncGridCache(...)' 在 body 触发, 不然 body 不会因 allPhotos 变化重新求值
    ///   拆 static 避免 SwiftUI 推断 'body 依赖 model.grid.X' 误触发 view update
    static func syncGridCache(model: ContentViewModel, allPhotos: [Photo], folders: [Folder], allTags: [Tag]) {
        // V6.428 删了 V6.423 推送逻辑, V6.430 加回 (但用 helper 拆出, 让 body 不显式依赖 model.grid)
        if model.grid.allPhotos.count != allPhotos.count {
            model.grid.allPhotos = allPhotos
        }
        if model.grid.folders.count != folders.count {
            model.grid.folders = folders
        }
        if model.grid.allTags.count != allTags.count {
            model.grid.allTags = allTags
        }
    }

}
