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
    @Query(sort: [SortDescriptor(\Folder.order), SortDescriptor(\Folder.createdAt)])
    private var folders: [Folder]
    @Query(sort: [SortDescriptor(\Tag.order), SortDescriptor(\Tag.createdAt)])
    private var tags: [Tag]
    // P4.1: 用户自定义智能文件夹 — order 升序
    //   @Query 不支持 SortDescriptor 数组, 用单一 sort key, 同 order 时 SwiftData 自然 order
    @Query(sort: \SmartFolder.order, order: .forward) private var smartFolders: [SmartFolder]
    @Query private var allPhotos: [Photo]

    // SwiftData 上下文
    @Environment(\.modelContext) private var modelContext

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
    @AppStorage("sidebar.section.more") private var isMoreExpanded: Bool = true
    @AppStorage("sidebar.section.albums") private var isAlbumsExpanded: Bool = true
    @AppStorage("sidebar.section.smartFolders") private var isSmartFoldersExpanded: Bool = true
    @AppStorage("sidebar.section.folders") private var isFoldersExpanded: Bool = true
    @AppStorage("sidebar.section.tags") private var isTagsExpanded: Bool = true

    // 弹窗控制
    // V6.11: newName 拆 newFolderName + newTagName——之前 2 alert 共享 @State
    //   取消后再开旧值会残留, placeholder 不一致
    @State private var showingNewFolderAlert = false
    @State private var showingNewTagAlert = false
    @State private var newFolderName = ""
    @State private var newTagName = ""

    // 拖拽目标高亮
    @State private var dropTargetFolderID: UUID?
    // V3.6.12: 拖到 trash 行的高亮状态
    @State private var isTrashDropTargeted: Bool = false

    // ─── 计算重复图数量 + 各 section 计数 (V6.19.2 P0 #11: 单遍 O(n)) ───
    // 之前 libraryCounts tuple computed 5 遍 O(n) + duplicateCount 2-3 遍 = 7-8 遍
    // 现在 PhotoStatsSnapshot 2 遍 O(n) (1 遍累加 + 1 遍算 duplicate)
    // V6.95.10 (V-4 P2 T12): 一次性回填 guard — 旧数据 order 全 0
    //   SwiftData lightweight migration 加 order: Int = 0 字段, 旧数据全 0
    //   首次启动回填一次 (按 createdAt 顺序赋值 0, 1, 2...), 后续不再触发
    //   注: macOS EditMode 不可用 (iOS-only API, 跟 listSectionSpacing 同源)
    //   改用 List .onMove 直接挂载, macOS 14+ List 自动响应 trackpad 拖动
    @State private var didBackfillSortOrder = false

    // V6.20.0 (code audit fix #6): 走 ContentViewModel.libraryStats 缓存 (count invalidation)
    //   之前每次 body 重渲重算 — @Query 任何 write 触发整库 2 遍 O(n) 扫描
    //   现在模型层缓存, count 不变复用 cache; count 变触发失效重算
    // V6.28: libraryStats 在 model.grid
    private var libraryStats: PhotoStatsSnapshot { model.grid.libraryStats }
    // V6.95.3 (visual V-1.1): colorScheme 注入 — folder drop target 走 Surface.dropTarget(for:)
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // V4.1.0f: 侧栏完全"无 UI"——hide 按钮搬回主工具栏
        //   视觉上侧栏直接从 section header 开始（更紧凑）
        // V5.31: .regularMaterial → .bar——更 subtle, 镜像 macOS Photos 风格
        //   - .regularMaterial: 明显雾化, light 模式偏灰白 (V4.1.0d 加)
        //   - .bar: macOS 标准 sidebar 材质, 微妙 vibrancy, light 模式近透明
        //   - Photos.app sidebar 是 .bar 类似质感 (系统 thin material)
        // V4.21.0 撤回历史: 试过 .glassEffect(.regular) 有 outline 痕迹, 不再试
        sidebarContent
            // V6.125 (a11y P1): sidebar 整体 a11y landmark
            //   .contain 保留 child focus (SidebarRow / SidebarSectionHeader a11y 不受影响)
            //   value 算 5 个 section 展开数量, 动态朗读 "3 / 5 段展开"
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Copy.a11ySidebarLabel)
            .accessibilityValue(
                Copy.a11ySidebarSectionCount(
                    [isMoreExpanded, isAlbumsExpanded, isSmartFoldersExpanded, isFoldersExpanded, isTagsExpanded].filter { $0 }.count,
                    total: 5
                )
            )
            .accessibilityAddTraits(.isHeader)
            .background(.bar)
    }

    /// V4.1.0f 移除：sidebarTopBar 整个组件删除（hide 按钮回到主工具栏）
    ///   之前 V4.1.0e 留的 sidebarTopBar 已经完全空（只有 Spacer + hide）——彻底删除
    ///   侧栏顶部不再有 30pt 高的"假控制面板"

    /// V3.5.15: 纯导航侧栏，搜索在工具栏（V3.5.14 的侧栏顶部搜索框已移除）
    /// V4.0.0.5: 把原 body 内的 List 抽到独立 var，让 sidebarTopBar + sidebarContent 组装
    /// V6.96: 顶部 + 底部加 padding — 跟 macOS 真版 sidebar 一致 (breathing room)
    ///   之前 List 顶/底贴 sidebar 边缘, 视觉上挤
    @ViewBuilder
    private var sidebarContent: some View {
        List(selection: $selection) {
            // V4.1.0 重构: 5 段清晰分层（Photos.app 风格）
            //   1. 我的图馆（含智能项 + 智能文件夹）
            //   2. 我的文件夹
            //   3. 标签
            //   4. 最近删除（单独 section，底部独立入口）
            //   5. 存储信息（在 List 外，固定在侧栏底部）

            // 2026-06-29 (B1-B6 改造 V6.95.50): 我的图馆 5 行 → 3 段扁平化
            //   取消"图库" DisclosureGroup, "全部" 不再单独显示 (用户从 selection 默认 .all 进入图库视图)
            //   5 行 (待整理/重复图/最近7天/大图) + 最近删除 → "更多项目" section
            //   智能文件夹 + 我的文件夹 → "相簿" section (Photos 真版命名)
            //   命名: "我的图馆" → "图库", "我的文件夹" → "相簿" (跟 Photos 真版一致)
            //   Photos 真版: 顶部无 "图库" 段, "全部" 默认 selection, 视觉更紧凑

            // ─── 更多项目 (待整理/重复图/最近7天/大图/最近删除) ───
            DisclosureGroup(isExpanded: $isMoreExpanded) {
                sidebarRow(icon: "tray", label: Copy.sidebarUnfiled, count: libraryStats.unfiledCount, target: .unfiled)
                if libraryStats.duplicatePhotoCount > 0 {
                    sidebarRow(icon: "doc.on.doc", label: Copy.sidebarDuplicates, count: libraryStats.duplicatePhotoCount, target: .duplicates, iconColor: SidebarStyle.iconColorDuplicate)
                }
                sidebarRow(icon: "clock.arrow.circlepath", label: Copy.sidebarRecent7Days, count: libraryStats.recent7DaysCount, target: .recent7Days, iconColor: SidebarStyle.iconColorRecent)
                sidebarRow(icon: "externaldrive", label: Copy.sidebarLargeFiles, count: libraryStats.largeFilesCount, target: .largeFiles, iconColor: SidebarStyle.iconColorLarge)
                // V6.95.50: 最近删除 内嵌在 '更多项目' 段底部, 跟 DisclosureGroup 展开同步
                sidebarRow(
                    icon: "trash",
                    label: Copy.sidebarRecentlyDeleted,
                    count: libraryStats.trashedCount,
                    target: .recentlyDeleted,
                    iconColor: libraryStats.trashedCount > 0 ? SidebarStyle.iconColorTrash : nil
                )
                .dropDestination(for: URL.self) { urls, _ in
                    handleTrashDrop(urls: urls)
                } isTargeted: { isTargeted in
                    isTrashDropTargeted = isTargeted
                }
                .background(
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(isTrashDropTargeted ? Surface.warningOrange.opacity(0.28) : Color.clear)
                        .padding(-4)
                )
                .animation(Animations.interactive, value: isTrashDropTargeted)
            } label: {
                SidebarSectionHeader(Copy.sidebarMoreItems, isExpanded: $isMoreExpanded)
            }

            // ─── 相簿 (智能文件夹 + 我的文件夹, Photos 真版命名) ───
            DisclosureGroup(isExpanded: $isAlbumsExpanded) {
                // 智能文件夹 (内嵌 DisclosureGroup 保持子段折叠独立)
                DisclosureGroup(isExpanded: $isSmartFoldersExpanded) {
                    ForEach(smartFolders) { sf in
                        smartFolderRow(sf)
                    }
                    SidebarFooterButton(action: onCreateSmartFolder) {
                        Label(Copy.sidebarNewSmartFolder, systemImage: "sparkles")
                    }
                } label: {
                    SidebarSectionHeader(Copy.sidebarSectionSmartFolders, isExpanded: $isSmartFoldersExpanded)
                }

                // 我的文件夹
                // V6.95.10 (V-4 P2 T12): folder 拖拽排序
                //   .onMove 接 source/destination IndexSet/Int, moveFolders 更新 order
                //   拖动期间 EditMode 必须 .active (用 EditButton 切换)
                DisclosureGroup(isExpanded: $isFoldersExpanded) {
                    ForEach(folders) { folder in
                        folderSidebarRow(folder)
                    }
                    .onMove(perform: moveFolders)
                    SidebarFooterButton {
                        newFolderName = ""
                        showingNewFolderAlert = true
                    } label: {
                        Label(Copy.newFolder, systemImage: "plus.circle")
                    }
                } label: {
                    SidebarSectionHeader(Copy.sidebarSectionFolders, isExpanded: $isFoldersExpanded)
                }
            } label: {
                SidebarSectionHeader(Copy.sidebarSectionAlbums, isExpanded: $isAlbumsExpanded)
            }

            // ─── 标签 ───
            DisclosureGroup(isExpanded: $isTagsExpanded) {
                // V6.95.10: tag 拖拽排序
                ForEach(tags) { tag in
                    sidebarRow(
                        icon: "tag",
                        label: tag.name,
                        count: PhotoStats.inLibraryCount(tag),
                        target: .tag(tag.id),
                        iconColor: Color(hex: tag.colorHex)
                    )
                    .contextMenu {
                        Button(role: .destructive) {
                            deleteTag(tag)
                        } label: {
                            Label(Copy.deleteTag, systemImage: IconNames.trash)
                        }
                    }
                }
                .onMove(perform: moveTags)

                SidebarFooterButton {
                    newTagName = ""
                    showingNewTagAlert = true
                } label: {
                    Label(Copy.newTag, systemImage: "plus.circle")
                }
            } label: {
                SidebarSectionHeader(Copy.sidebarSectionTags, isExpanded: $isTagsExpanded)
            }

        }  // 2026-06-29: 最近删除 已内嵌到 "更多项目" DisclosureGroup 内部, 此处不重复

        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .listRowSeparator(.hidden)
        // V6.95.10 (V-4 P2 T12): 一次性回填 — 旧数据 order 全 0 时按 createdAt 顺序赋值
        //   V6.68/V6.75 教训: 不用 custom migration stage, 改 runtime 回填 (SwiftData 自动持久化)
        .onAppear { backfillSortOrderIfNeeded() }
        // V6.95.8.3 (V-5 T9): macOS 删 .listSectionSpacing — iOS-only API
        //   SwiftUI 源码 @available(macOS, unavailable) — macOS 完全不可用
        //   之前 3 次 hotfix (.md / .standard / .default) 都错 — API 本身 macOS 不存在
        //   macOS List 走 NSTableView, section 间距靠 SwiftUI 自身 layout (0pt)
        //   Photos 真版 macOS sidebar: section 间 0pt 间距, section 边界靠 SidebarSectionHeader
        //     顶/底 padding 视觉断行 (已有, V6.96 加 12pt 上下)
        //   删 .listSectionSpacing 整段, T9 撤回 — 视觉上 V6.96 已加的 12pt 顶/底 padding 足够
        // V6.96: 顶部 + 底部 padding — 跟 macOS 真版 sidebar 一致 (breathing room)
        //   之前 List 顶/底贴 sidebar 边缘, 视觉上挤
        //   12pt 上下 — macOS Sonoma+ System Settings sidebar 顶/底 padding 标准
        .padding(.top, 12)
        .padding(.bottom, 12)
        // V5.51: "图馆" → "图库" typo 修复 + 走 Term.library 字典
        // V6.95.10 (V-4 P2 T12): 删 EditButton (macOS 不可用 EditMode)
        //   改用 List .onMove + macOS 14+ List trackpad 拖动支持 (按住 row 直接拖)
        //   用户无需切模式, 直觉拖拽 (Finder 真版行为)
        .navigationTitle(Term.library)

        .alert(Copy.newFolder, isPresented: $showingNewFolderAlert) {
            TextField(Copy.folderNamePlaceholder, text: $newFolderName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.create) { createFolder() }
        }

        .alert(Copy.newTag, isPresented: $showingNewTagAlert) {
            TextField(Copy.tagNamePlaceholder, text: $newTagName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.create) { createTag() }
        }
    }

    // MARK: - 侧栏顶部搜索框（V3.5.14 Photos.app 风格 — V3.5.15 已移除）

    /// 统一风格的侧栏 item row
    /// - icon: SF Symbol 名称
    /// - label: 显示文字
    /// - count: 右侧计数（nil = 不显示）
    /// - target: 点击后设置的 selection
    /// - iconColor: 图标颜色（nil = secondary 默认；标签用 tag 颜色）
    @ViewBuilder
    private func sidebarRow(
        icon: String,
        label: String,
        count: Int? = nil,
        target: SidebarSelection,
        iconColor: Color? = nil
    ) -> some View {
        SidebarRow(
            icon: icon,
            iconColor: iconColor,
            label: label,
            count: count,
            isSelected: selection == target,
            action: { selection = target }
        )
        .tag(target)
    }


}

// MARK: - V6.95.4 (visual V-2.4): SidebarSectionHeader — 4 个 DisclosureGroup label 共享
//   之前 4 处 hardcode:
//     - .padding(.top, 6) / .padding(.bottom, 2) — 跟 SidebarStyle.headerPaddingTop/Bottom 不一致
//     - 无 hover 反馈 (Photos 真版 sidebar section header 整行 hover 0.04 灰底)
//   1 个 view 处理 4 处:
//     - padding 走 SidebarStyle token (top: 10, bottom: 8, horizontal: 12)
//     - hover bg 0.04 opacity + RoundedRectangle(Radius.sm) — Photos 真版风格
//     - 点击 toggle DisclosureGroup isExpanded (Photos 真版 sidebar header 可点)
//     - VoiceOver 加 isExpanded trait + hint — accessibility 收口 (P2-4 提前)
