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

    // MARK: - 原有方法（保留）

    private func createFolder() {
        let trimmed = newFolderName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let folder = Folder(name: trimmed)
        modelContext.insert(folder)
        modelContext.saveWithLog()
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .folder(folder.id)
    }

    private func deleteFolder(_ folder: Folder) {
        modelContext.delete(folder)
        modelContext.saveWithLog()
        // V6.08: UUID 比较, 不再 .folder(Folder) .id 比较
        if case .folder(let id) = selection, id == folder.id {
            selection = .all
        }
    }

    private func createTag() {
        let trimmed = newTagName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let randomColor = TagColors.presets.randomElement() ?? "#5B8FF9"
        let tag = Tag(name: trimmed, colorHex: randomColor)
        modelContext.insert(tag)
        modelContext.saveWithLog()
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .tag(tag.id)
    }

    private func deleteTag(_ tag: Tag) {
        modelContext.delete(tag)
        modelContext.saveWithLog()
        // V6.08: UUID 比较
        if case .tag(let id) = selection, id == tag.id {
            selection = .all
        }
    }

    // V6.95.10 (V-4 P2 T12): folder 拖拽 — 更新 order 字段
    //   SwiftData @Query 自动按 [order, createdAt] 重排, modelContext.saveWithLog() 持久化
    //   macOS 14+ List .onMove 跟 trackpad 拖动集成, 用户按住 row 拖即可
    //   顺序: 重新分配 order 让 list 保持单调递增 (0, 1, 2...) 避免 order 数值漂移
    private func moveFolders(from source: IndexSet, to destination: Int) {
        var reordered = folders
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, folder) in reordered.enumerated() {
            folder.order = index
        }
        modelContext.saveWithLog()
    }

    // V6.95.10: tag 拖拽 — 跟 moveFolders 同模式
    private func moveTags(from source: IndexSet, to destination: Int) {
        var reordered = tags
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, tag) in reordered.enumerated() {
            tag.order = index
        }
        modelContext.saveWithLog()
    }

    // V6.95.10: 一次性回填 — 旧数据 order 全 0, 按 createdAt 顺序赋 0, 1, 2...
    //   guard @State didBackfillSortOrder 避免重复触发
    //   SwiftData lightweight migration 加 order: Int = 0 字段, V3 → V4 自动加列 (default 0)
    //   但默认 0 会让 list 顺序跟 createdAt 顺序不一致, 需要运行时回填
    //   V6.68/V6.75 教训: 不用 custom migration stage (闭包在 SQLite store 跑有 abort 风险)
    //   改用 runtime 回填, 一次性, 安全
    private func backfillSortOrderIfNeeded() {
        guard !didBackfillSortOrder else { return }
        didBackfillSortOrder = true
        // Folder: 检测是否需要回填
        let foldersNeedBackfill = folders.contains(where: { $0.order == 0 })
            && folders.contains(where: { $0.order != 0 })
        if !foldersNeedBackfill {
            // 全 0 或全非 0: 第一次回填 (按 createdAt 顺序赋值)
            let sortedFolders = folders.sorted { $0.createdAt < $1.createdAt }
            for (index, folder) in sortedFolders.enumerated() {
                folder.order = index
            }
        }
        // Tag: 同模式
        let tagsNeedBackfill = tags.contains(where: { $0.order == 0 })
            && tags.contains(where: { $0.order != 0 })
        if !tagsNeedBackfill {
            let sortedTags = tags.sorted { $0.createdAt < $1.createdAt }
            for (index, tag) in sortedTags.enumerated() {
                tag.order = index
            }
        }
        modelContext.saveWithLog()
    }

    private func handlePhotoDrop(urls: [URL], to folder: Folder) -> Bool {
        // V3.6.33: 从 [NSItemProvider] + public.text UUID 改为 [URL] + fileURL 查找
        //   .dropDestination(for: URL.self) 直接给 [URL]（已 deserialized）
        //   按 fileURL 在 allPhotos 找 Photo 对象（fileURL 是 SwiftData @Model 字段，unique）
        //   比旧版本少一层 NSItemProvider + 异步 loadDataRepresentation
        //
        // V3.5.18 修复 crash 模式仍然适用：捕获持久化 ID（folderID）+ context，
        // SwiftData @Model 对象在主线程上操作。

        // 主线程上捕获所有需要的状态
        let folderID = folder.persistentModelID
        let capturedContext = modelContext
        let capturedAllPhotos = allPhotos  // 查 photo 用的快照
        // V3.6.52: 从 photoSelection 派生 selectedIDs 快照（drag 期间防逸出）
        let capturedSelectedIDs = photoSelection.selectedIDs

        // 找到拖动的 photo（按 fileURL 匹配）
        // 多选时：拖动的是单张（.draggable 是 per-view），但如果用户在多选状态拖了被选中的那张，
        // 我们把整个 selectedIDs 一起移动到 folder
        let draggedFileURLs = Set(urls)
        let draggedPhotos = capturedAllPhotos.filter { draggedFileURLs.contains($0.fileURL) }
        guard !draggedPhotos.isEmpty else { return false }

        performMove(
            draggedPhotos: draggedPhotos,
            folderID: folderID,
            folderName: folder.name,
            selectedIDs: capturedSelectedIDs,
            context: capturedContext
        )
        return true
    }

    /// 实际执行移动（主线程，已验证所有对象有效）
    private func performMove(
        draggedPhotos: [Photo],
        folderID: PersistentIdentifier,
        folderName: String,
        selectedIDs: Set<UUID>,
        context: ModelContext
    ) {
        // V3.5.20 修复崩溃：performMove 不再走 ImageGalleryUndoManager.registerAction
        // V3.6.33: 多选时整组移动：拖动的是被选中的图，就移动整个 selectedIDs
        // V6.10: undo 恢复——undoManager 从 ContentView 注入 (init let)
        //   跟 ContentViewModel.batchMove (L803) 模式一致:
        //   action 闭包做实际 move + save, undo 闭包回滚 folder + save

        // 重新获取 folder（如果原对象已删除，这里会返回 nil）
        guard let folder = context.model(for: folderID) as? Folder else { return }

        // 多选判断：被拖的任一 photo 在 selectedIDs 中 → 移动整组
        let draggedIDs = Set(draggedPhotos.map { $0.id })
        let idsToMove: Set<UUID>
        if !selectedIDs.isEmpty && !draggedIDs.intersection(selectedIDs).isEmpty {
            idsToMove = selectedIDs
        } else {
            idsToMove = draggedIDs
        }

        // 拉取要移动的 photos（V6.11: 一次 fetch 替 N+1——N 张图 = N 次 SQLite round-trip
        //   之前 for id in idsToMove { FetchDescriptor; fetch; first } 每次拖 100 张 = 100 次
        //   改 #Predicate { idsToMove.contains($0.id) } 一次拿所有, 跟 ContentViewModel.batchMove 模式一致
        // V6.62 (P3.1): try? → do/catch + toast 错误 — 之前静默 fail-open (drag drop 完全无反馈)
        let photos: [Photo]
        do {
            photos = try context.fetch(FetchDescriptor<Photo>(predicate: #Predicate { idsToMove.contains($0.id) }))
        } catch {
            // V6.62: fetch 失败 (DB corruption / schema mismatch) toast 提示 — 之前静默无响应
            model.enqueueToast(
                Copy.toastBatchMoveFetchFailed(error.localizedDescription),
                type: .error
            )
            return
        }
        guard !photos.isEmpty else { return }

        // V6.14.9: 砍 `undoManager.registerAction` — 跟 ContentViewModel.batchMove (V6.14.4) 同根
        //   根因: registerAction → Foundation.UndoManager.registerUndo(withTarget:) 把
        //   ImageGalleryUndoManager 强引用, 加 action 闭包强捕获 self → 强引用环
        //   在 Swift Testing @MainActor + ModelContainer + run loop 组合下死锁
        //   SidebarView.performMove 之前没人 follow up batchMove 的修法
        //   现在统一砍 — undo 走回收站恢复 (跟 batchMove 同处理)
        //   后续 V6.14.10 重做 ImageGalleryUndoManager (自写 stack) 再恢复
        for photo in photos {
            photo.folder = folder
        }
        context.saveWithLog()
    }

    // V3.6.12 + V3.6.33: 拖到 trash 行的处理器
    private func handleTrashDrop(urls: [URL]) -> Bool {
        // 主线程上捕获状态
        let capturedContext = modelContext
        let capturedAllPhotos = allPhotos
        // V3.6.52: 从 photoSelection 派生 selectedIDs 快照（drag 期间防逸出）
        let capturedSelectedIDs = photoSelection.selectedIDs

        let draggedFileURLs = Set(urls)
        let draggedPhotos = capturedAllPhotos.filter { draggedFileURLs.contains($0.fileURL) }
        // V6.10: 拖入 Finder 外部文件 (在 allPhotos 里查不到) → false 让 SwiftUI 走 no-drop 光标
        guard !draggedPhotos.isEmpty else { return false }

        // V6.10: 拿 trashed 数量, 0 时返 false (不消费 drop). 之前 return true 无条件,
        //   即便 photo 全部已在 trash 没真删也消费, 视觉/光标反馈错
        let trashedCount = performTrash(
            draggedPhotos: draggedPhotos,
            selectedIDs: capturedSelectedIDs,
            context: capturedContext
        )
        return trashedCount > 0
    }

    /// 实际执行 recycle（trash drop 用）
    /// - Returns: 实际 trash 的照片数 (过滤已在 trash / 找不到的)
    private func performTrash(
        draggedPhotos: [Photo],
        selectedIDs: Set<UUID>,
        context: ModelContext
    ) -> Int {
        // 多选时整组 trash：拖动的是被选中的图，就 trash 整组
        let draggedIDs = Set(draggedPhotos.map { $0.id })
        let idsToTrash: Set<UUID>
        if !selectedIDs.isEmpty && !draggedIDs.intersection(selectedIDs).isEmpty {
            idsToTrash = selectedIDs
        } else {
            idsToTrash = draggedIDs
        }

        // 拉取 photos（V6.11: 一次 fetch 替 N+1, 跟 performMove 同模式）
        //   之前 N 张 trash = N 次 fetch, 改 #Predicate { idsToTrash.contains($0.id) } 一次
        // V6.62 (P3.2): try? → do/catch + toast 错误 — 跟 performMove 同模式
        let allPhotos: [Photo]
        do {
            allPhotos = try context.fetch(FetchDescriptor<Photo>(predicate: #Predicate { idsToTrash.contains($0.id) }))
        } catch {
            // V6.95.0: 之前错用 toastBatchMoveFetchFailed (拖到废纸篓的 fetch 失败用移动文案, 用户看不懂)
            model.enqueueToast(
                Copy.toastTrashFetchFailed(error.localizedDescription),
                type: .error
            )
            return 0
        }
        // V6.11: 过滤掉已在 trash 的——保留原 isInTrash 过滤
        let photos = allPhotos.filter { !$0.isInTrash }
        guard !photos.isEmpty else { return 0 }

        // recycle（软删）
        let service = RecycleBinService(storage: .shared, modelContext: context)
        for photo in photos { service.recycle(photo) }
        return photos.count
    }

    // 拖拽高亮背景（V3.5.17：fill + border，Photos.app 风格）
    // V3.6.36: 改用 springGentle 替换 quick（0.15s 太快，视觉像突现）
    //   + 0.20 → 0.28 透明度（更明显）+ 加 .shadow 让高亮有"抬起"感
    private func folderDropHighlight(_ folder: Folder) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.sm)
                .fill(dropTargetFolderID == folder.id
                      ? Surface.dropTarget(for: colorScheme)
                      : Color.clear)
                .padding(-4)
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(dropTargetFolderID == folder.id
                        ? Color.accentColor
                        : Color.clear,
                        lineWidth: 2)
                .padding(-4)
                // V6.66 (Wave 2 调用点迁移): drop target 阴影改 Elevation.standard
                //   之前: hardcode radius 6 + opacity 0.4 (accent)
                //   现在: standard.radius 6 + 标准 elevation opacity (但用 accent 颜色强调 drop)
                //   token 提供 radius / y 单一真相源, color 仍走 accent (drop 强提示)
                .shadow(
                    color: dropTargetFolderID == folder.id
                        ? Color.accentColor.opacity(0.4)
                        : .clear,
                    radius: Elevation.standard.radius,
                    y: Elevation.standard.y
                )
        }
        .animation(Animations.springGentle, value: dropTargetFolderID == folder.id)
    }

    // V3.5.8：把 ForEach 里的复杂修饰符链抽出（修类型检查超时）
    @ViewBuilder
    private func folderSidebarRow(_ folder: Folder) -> some View {
        sidebarRow(
            icon: folder.icon,
            label: folder.name,
            // V3.6.4：用 PhotoStats 排除 trashed 的（之前 folder.photos.count 包含 trashed，
            // 跟 grid 在 .folder 视图下显示的图数不一致）
            count: PhotoStats.inLibraryCount(folder),
            // V6.08: 传 UUID 而非 @Model 引用
            target: .folder(folder.id)
        )
        .background(folderDropHighlight(folder))
        // V3.6.33: .onDrop(of: [.text]) → .dropDestination(for: URL.self)
        // 配对 .draggable(URL) 现代 API 对
        .dropDestination(for: URL.self) { urls, _ in
            handlePhotoDrop(urls: urls, to: folder)
        } isTargeted: { isTargeted in
            if isTargeted {
                dropTargetFolderID = folder.id
            } else if dropTargetFolderID == folder.id {
                dropTargetFolderID = nil
            }
        }
        .contextMenu {
            Button(role: .destructive) {
                deleteFolder(folder)
            } label: {
                Label(Copy.deleteFolder, systemImage: IconNames.trash)
            }
        }
    }

    // P4.1: 智能文件夹 row — 跟 folderSidebarRow 类似, 但用 .smartFolder(UUID) target
    //   P4.1.1: count 实际算 (用 PhotoStats.smartFolderCount + sf.decodedFilter)
    @ViewBuilder
    private func smartFolderRow(_ sf: SmartFolder) -> some View {
        sidebarRow(
            icon: sf.iconName,
            label: sf.name,
            // P4.1.1: 实际算 count — 跟 V6.11 教训一致, 用 filtered() result 不用 photos input
            count: PhotoStats.smartFolderCount(allPhotos, smartFolderFilter: sf.decodedFilter),
            target: .smartFolder(sf.id)
        )
        // P4.1.1: 右键删除入口 (跟 folder 类似)
        .contextMenu {
            Button(role: .destructive) {
                deleteSmartFolder(sf)
            } label: {
                Label(Copy.sidebarDeleteSmartFolder, systemImage: IconNames.trash)
            }
        }
    }

    /// P4.1: 删除 SmartFolder — 跟 deleteFolder 类似, 从 modelContext 移除
    private func deleteSmartFolder(_ sf: SmartFolder) {
        modelContext.delete(sf)
        // 如果当前 sidebarSelection 指向这个 SmartFolder, 自动切回 .all
        //  (因为下次访问时 fetch 返 nil, 见 ContentViewModel.currentSmartFolder)
        if selection == .smartFolder(sf.id) {
            selection = .all
        }
        // V6.74.3: saveWithLog 替代 try? modelContext.save() — 同文件 L298/305/318/325 pattern
        //   失败时 Logger.swiftData.error 留诊断 (SidebarView 没 enqueueToastHandler, 只 log)
        modelContext.saveWithLog()
    }

    /// P4.1.1: 触发智能文件夹创建 sheet — 拿当前 model.filterState 作初值快照
    ///   snapshot 避免 sheet 打开后用户改 toolbar filter 干扰预览
    /// V6.28: pendingSmartFolderFilter + showingNewSmartFolderSheet 在 model.grid
    private func onCreateSmartFolder() {
        model.grid.pendingSmartFolderFilter = model.filterState
        model.grid.showingNewSmartFolderSheet = true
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
struct SidebarSectionHeader: View {
    let title: String
    @Binding var isExpanded: Bool
    @State private var isHovered = false

    init(_ title: String, isExpanded: Binding<Bool>) {
        self.title = title
        self._isExpanded = isExpanded
    }

    var body: some View {
        Text(title)
            .font(SidebarStyle.headerFont)
            .foregroundStyle(SidebarStyle.headerColor)
            .textCase(.uppercase)
            .tracking(0.8)
            .padding(.horizontal, SidebarStyle.headerPaddingHorizontal)
            .padding(.top, SidebarStyle.headerPaddingTop)
            .padding(.bottom, SidebarStyle.headerPaddingBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Color.primary.opacity(isHovered ? 0.04 : 0.0))
                    .padding(.horizontal, 4)
            )
            .animation(Animations.standard, value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
            .onTapGesture {
                isExpanded.toggle()
            }
            .accessibilityElement(children: .combine)
            // V6.95.5.4: 删 .isExpanded trait (不是 AccessibilityTraits 成员)
            //   改用 .accessibilityValue 表达展开状态 — VoiceOver 读"已展开"或"已折叠"
            .accessibilityValue(isExpanded ? "已展开" : "已折叠")
            .accessibilityLabel(title)
            .accessibilityHint(isExpanded ? "点击折叠" : "点击展开")
    }
}

// V6.95.8 (V-5 T8): Sidebar footer button — 3 个新建入口 (智能/文件夹/标签) 统一视觉锤
//   之前 3 个 footer 用 ButtonStyle(.plain) + Typography.sidebarCount, 跟普通 row 视觉无差
//   用户找不到"新建"入口
//   Photos 真版: footer button 用 secondary text color + 8pt opacity, 微妙但可识别
//   hover 升 1.0 opacity (标准 hover 反馈) + accent tint
//   抽 SidebarFooterButton 组件: 集中 8pt horizontal padding + 0.85 opacity + hover 视觉锤
struct SidebarFooterButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            label()
                .font(Typography.sidebarCount)
                .foregroundStyle(isHovered ? Color.accentColor : .secondary)
                .opacity(isHovered ? 1.0 : 0.85)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(Color.accentColor.opacity(isHovered ? 0.08 : 0.0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(Animations.toolbarHover, value: isHovered)
    }
}

#Preview {
    // P4.1.1: model parameter 加进 init 后, Preview 用 suite 隔离 UserDefaults
    //   suite 独立, 不污染 standard 也不持久化
    let previewDefaults = UserDefaults(suiteName: "com.iridescent.ImageGallery.preview") ?? .standard
    SidebarView(
        selection: .constant(.all),
        photoSelection: .constant(SelectionState()),
        thumbnailSize: .constant(170),
        sortOption: .constant(.importedAtDesc),
        model: ContentViewModel(settings: UserSettings(defaults: previewDefaults))
    )
    .frame(width: SheetMetrics.sidebarPreviewWidth, height: SheetMetrics.sidebarPreviewHeight)
}
