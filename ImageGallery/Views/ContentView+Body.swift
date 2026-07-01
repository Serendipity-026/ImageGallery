//
//  ContentView+Body.swift
//  ImageGallery
//
//  ContentView body (520 行, 1-indexed 192-711)
//  V6.96.43 (UI refactor): 从 ContentView.swift 抽出 — 1 抽 520 行
//    - var body: some View { bodyContent } (1-line wrapper) 留主 file
//    - var bodyContent 移到 extension (跨 file computed view 范式)
//    - SwiftUI 5.10+ 允许: protocol requirement body 在主 type, bodyContent 在 extension 是普通 computed property
//    - 跟 V6.96.39.1 DetailView 抽 body 范式完全一致
//
//  body 段 (520 行):
//    - ZStack (body 内 mainLayout 主体) — 193-202
//    - V4.0.0 抽出 importDuplicateCheck 状态到 binding — 305-310 (showingDuplicateCheck helper)
//    - V4.10.0 抽 3 区块到 pane — 342-380 (mainLayout)
//    - V3.5.17 PathBar 已禁用注释 — 382-395
//    - V4.36.x ActiveFiltersBar — 396-406 (pathBarPane)
//    - V3.6.32 mainSplitPane 圈选 gesture — 408-532 (mainSplitPane)
//    - V6.31.1 transition modifier — 571-711 (gridPane + 其他)
//  0 业务代码改动, 0 视觉/行为变化
//

import SwiftUI

extension ContentView {
    var bodyContent: some View {
    var bodyContent: some View {
        ZStack {
            mainLayout
            // V6.124 (a11y P0-c): app-level landmark
            //   跟 .navigationTitle 配合, VoiceOver 进 app 朗读 "图库, 全部, 标题" 1 次
            //   0 屏蔽 child focus (MainLayoutView / MainSplitView / PhotoGridView 内部 a11y 不受影响)
            .accessibilityLabel(Copy.a11yAppLabel)
            // V6.33.1: Dynamic Type 注入 — 用户选的 fontScale 走 .dynamicTypeSize 环境
            //   只影响用 semantic font 的 view (V6.34 慢慢把 Typography 迁 semantic)
            .environment(\.dynamicTypeSize, model.settings.appFontScale.dynamicTypeSize)
            // V6.96.21 (P2-5 polish): 窗口 title bar 显隐逻辑跟 Photos 真版对齐
            //   之前: .navigationTitle + .navigationSubtitle 走 macOS 默认 .visible 模式
            //     窗口顶部: traffic lights + title text (大字 "全部") + subtitle text ("666 张 · 215.9 MB") + toolbar
            //     title 跟 subtitle 占据 2 行独立空间, toolbar 在第 3 行 — 视觉"3 层堆叠"
            //     subtitle 跟 status bar 底部 "全部 666 张 · 215.9 MB" 完全重复
            //   Photos 真版: traffic lights + toolbar (inline) — title 视觉隐藏, 仍 .navigationTitle 给 Mission Control/Dock
            //   改:
            //     - .toolbarTitleDisplayMode(.inline) — title 跟 toolbar 同栏显示, 删独立 title 行
            //     - 删 .navigationSubtitle — 跟 status bar 重复, inline mode 下不显示
            //     - 保留 .navigationTitle — Mission Control/Dock/⌘⇥ 仍能看 section 名 (跟 Photos 真版一致)
            //   视觉对比:
            //     - 前: [traffic lights] [全部] [666 张 · 215.9 MB] [toolbar 5 段] — 2 行 title 区
            //     - 后: [traffic lights] [toolbar 5 段]                              — 1 行 unified 范式
            //   性能: 1 frame 0 开销 (.toolbarTitleDisplayMode 是 SwiftUI 内置)
            .navigationTitle(model.grid.currentViewTitle)
            .toolbarTitleDisplayMode(.inline)
            .preferredColorScheme(model.appearanceMode.colorScheme)
            // V5.59-2: 抽离 4 dialog + 4 onChange + 1 task 到 contentBodyModifiers 解决 type-check 超时
            // V6.28: grid 业务 closure 走 model.grid.X() — Core (startImport/restoreSelection/etc) 仍 model
            .contentBodyModifiers(
                model: model,
                bindableModel: bindableModel,
                bindableGrid: bindableGrid,
                settings: settings,
                modelContext: modelContext,
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags,
                smartFolders: smartFolders,
                selection: model.grid.selection,
                sidebarSelection: model.sidebarSelection,
                showSidebar: model.settings.showSidebar,
                filterState: model.filterState,
                visiblePhotos: model.grid.visiblePhotos,
                batchDeleteTitle: model.grid.batchDeleteTitle,
                duplicateDialogTitle: model.grid.duplicateDialogTitle,
                undoManager: model.undoManager,
                accentColor: model.accentColor,
                hasPurgedExpiredTrash: $hasPurgedExpiredTrash,
                // V6.130: 30 onX 闭包参数 → 1 个 BodyActions struct
                //   跟 V6.62 ToolbarActions 范式一致
                actions: BodyActions(
                    // Import / folder
                    onImport: { model.importVM.startImport() },
                    // V6.20.0: 3 个入口 (⌘N / ⌘⇧N / SidebarView '+') 都清空 newFolderName
                    onNewFolder: { model.grid.newFolderName = ""; model.grid.showingNewFolderAlert = true },
                    onCreateFolder: { model.createFolderFromAlert() },
                    onConfirmSkipDuplicates: { model.importVM.confirmSkipDuplicates() },
                    onConfirmImportAllDuplicates: { model.importVM.confirmImportAllDuplicates() },
                    onCancelDuplicateImport: { model.importVM.cancelDuplicateImport() },
                    // View
                    onResetFilters: { model.grid.resetFilters() },
                    onCopy: { model.grid.copyToPasteboard() },
                    onToggleSortDirection: { model.toggleSortDirection() },
                    // V6.13.3: sidebar toggle withAnimation 包裹
                    onToggleSidebar: { withAnimation(Animations.medium) { model.settings.showSidebar.toggle() } },
                    // Photo action
                    onSetRating: { model.grid.batchSetRating($0) },
                    onDelete: { model.grid.handleDelete() },
                    onPrev: { model.grid.goPrev() },
                    onNext: { model.grid.goNext() },
                    onSelectAll: { model.grid.selection = model.grid.selection.settingAll(in: model.grid.visiblePhotos) },
                    // Zoom
                    onZoomIn: { model.grid.zoomIn() },
                    onZoomOut: { model.grid.zoomOut() },
                    onResetZoom: { model.grid.resetThumbnailSize() },
                    // Export / return / space
                    onExport: { model.grid.batchExport() },
                    onReturn: { model.grid.enterImmersiveFromSelection() },
                    onSpace: { model.grid.showQuickLook() },
                    // Batch / trash
                    onBatchDelete: { model.grid.batchDelete() },
                    onEmptyTrash: { model.grid.emptyTrash() },
                    // Selection sidebar
                    onSelectionEscape: { model.grid.selection = .empty },
                    onRestoreSelection: { model.restoreSelection(model.settings.sidebarSelection) },
                    onSerializeSidebarSelection: { model.serializeSelection($0) },
                    onClearSelectionOnFilterChange: { model.grid.clearSelectionOnFilterChange() },
                    // Lifecycle
                    onPurgeExpiredTrashOnStartup: { model.purgeExpiredTrashOnStartup() },
                    onCheckStorage: { model.checkStorage() },
                    // V6.95.53: URL scheme handler consume
                    onConsumePendingPhotoId: { model.consumePendingPhotoId() },
                    // V6.139: 旧 defaultImportLocation → bookmark 迁移失败检测 (启动时弹 toast)
                    onCheckLegacyMigrationFailed: { model.checkLegacyMigrationFailed() }
                )
            )
        }
        // V6.95.50 (drop import bug fix): 删外层 .onDrop — 跟 MainSplitView (L561) 重复
        //   之前双 .onDrop 导致: 用户拖选 cell → cell .draggable 暴露 fileURL →
        //   外层 + 内层两个 .onDrop 都识别 → isDropTargeted=true → 弹 import overlay
        //   现在: 只 MainSplitView 挂, 单 .onDrop 正常
    }

    // V5.52-3: @Bindable shadow @State model——macOS 14+ 推荐模式
    //   让 body 内的 $model.X 走 Bindable dynamicMember subscript → Binding<T>
    //   pane builders 也 shadow 一份, 各自 body 范围独立
    // V6.28: Grid 业务 binding 走 bindableGrid (Bindable<GridViewModel>)——Core 仍 bindableModel
    var bindableModel: Bindable<ContentViewModel> { Bindable(model) }
    var bindableGrid: Bindable<GridViewModel> { Bindable(model.grid) }

    // V4.0.0: 抽出 importDuplicateCheck 状态到 binding（让 type-check 过得去）
    // V5.52-4: importDuplicateCheck 走 model, 这里直接构造 binding
    var showingDuplicateCheck: Binding<Bool> {
        Binding(
            get: { model.importVM.importDuplicateCheck != nil },
            set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
        )
    }

    // V4.0.0: 抽出批量删除确认 title（避免 body 内 string interpolation 触发 type-check 超时）
    // V5.52-4: 走 Copy 字典


    // V6.19.3 (P0 #13): 删 7 个 1-line forwarder (checkStorage/createFolderFromAlert/
    //   toggleSortDirection/copyToPasteboard/enterImmersive/enterImmersiveFromSelection/
    //   resetFilters)——caller 走 model.X() 闭包, 节省 7 行净代码 + 文档
    //   保留: syncTitlebarAccessory (有内部 logic) + 注释 (shareSelected 已删 + immersive 注释)

    // V5.52-8: 删 shareSelected (dead code, 0 caller)
    //   NSSharingServicePicker 路径从未被 wire 进来——V3.6.52 之后用 selection.selectedPhotos
    //   现如要加 share, 直接走 macOS 系统菜单 (Finder > Share) 或 toolbar 按钮
    // V6.19.0 (P0 #1): 走 NSSharingServicePicker (多图) + ShareLink (单图 cell 菜单)

    // V5.59-2: 拆出 helper 函数, 避免 .onChange body 复杂导致 type-check 超时
    // V6.95.1 (Part 6): showDetail onChange 路径整体删除, 此注释保留作为历史
    // V6.19.3 (P0 #13): titlebarAccessoryTooltip 1-line forwarder 删了, 这里直接走 model.X
    // V6.74.2: 删 syncTitlebarAccessory helper — TitlebarAccessoryController 整文件删, 无需 AppKit 桥接

    // V5.7: 砍 toggleFavorite()——工具栏 ❤ 收藏按钮已移除
    //   原逻辑：单选切换 / 多选批量反向——通过右键菜单评分 / 筛选 popover 替代

    // V4.8.0: 删 toolbarContent 定义——NSToolbar (AppKit) 接管所有 toolbar items
    // V4.9.1: 删 showViewOptions @State——View Options popover 改用 NSPopover 由 ToolbarController 管
    // V6.74.2: 删 V4.9.1 注释 — NSToolbar / ToolbarController 整文件删, SwiftUI .toolbar 接管所有 toolbar
    //   SwiftUI .toolbar 在 macOS 14+ 是首选实现, 跟 Photos 真版对齐 (.toolbar .primaryAction ⓘ + 9 items)
    //   新 toolbar 配置在 configureNSToolbar(window:) 方法里
    //   （V4.7.1-V4.7.7 7 个 commit 探索 SwiftUI toolbar 限制都失败）

    // 主布局（V3.5.17：拆到 Views/Layout/MainLayoutView.swift；V4.0.0 toolbar 迁出到 native .toolbar；V4.8.0 改为 NSToolbar；V6.105: Views/ 子目录化）
    // V4.10.0: 把 3 个区块抽到 private var pane（sidebarPane/gridPane/detailPane）
    //   避免 mainLayout body 内 100+ 行的 PhotoGridPane 闭包列表触发 type-check 超时
    var mainLayout: some View {
        MainLayoutView(
            pathBar: { pathBarPane },
            split: { mainSplitPane },
            showSidebar: Bindable(model.settings).showSidebar,
            undoManager: model.undoManager,
            toastQueue: model.toastQueue,
            immersivePhoto: Bindable(model.grid).immersivePhoto,
            immersiveIndex: Bindable(model.grid).immersiveIndex,
            visiblePhotos: model.grid.visiblePhotos,
            onImmersiveDismiss: { model.grid.immersivePhoto = nil },
            // V6.21.1 (Phase 1.2): toast close button → 用户主动 dismiss
            //   调 model.scheduleDismissToast() 移除队首 + 触发 next toast 显示
            onToastDismiss: { model.scheduleDismissToast() },
            // V6.95.1: 详情列回调 (immersive 内删除 / 错误信息) — 见下 immersiveDelete / immersiveError
            onImmersiveDelete: { photo in model.immersiveDelete(photo: photo) },
            onImmersiveError: { msg in model.showToast(msg, type: .error) },
            // V6.96.15 (P1-3): 沉浸式 f/1-5/d/0 快捷键回调
            //   onImmersiveFavorite: toggle 当前 photo 收藏 (rating 0 ↔ 5)
            //   onImmersiveRating: 直接设 rating (0-5, 0 = 清除)
            //   走 model.grid.batchSetRating 跟 V6.22.1 cell 右键 rating 同一 source
            onImmersiveFavorite: { photo in
                let target: Int = photo.isFavoriteComputed ? 0 : 5
                model.grid.batchSetRating(target)
            },
            onImmersiveRating: { photo, rating in
                model.grid.batchSetRating(rating)
            },
            // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner 三件套
            //   onAppear 已调 model.checkStorage() 写入 storageErrorMessage
            //   retry 重新检测, dismiss 主动清空 (用户确认后不再提示)
            storageError: model.storageErrorMessage,
            onRetryStorage: { model.checkStorage() },
            onDismissStorageError: { model.storageErrorMessage = nil }
        )
        // V6.74.6: 删 .onChange(of: isBoxSelecting) marquee hint dismiss 逻辑 — hint 整撤掉
    }

    // V3.5.17：PathBar 已禁用（用户偏好）
    // 保留 MainLayoutView 接口；空 @ViewBuilder 闭包 = EmptyView = 不占空间
    // 如要恢复：取消下面注释即可
    //
    // if !pathSegments.isEmpty {
    //     PathBar(
    //         segments: pathSegments,
    //         onNavigate: { target in
    //             if let target = target {
    //                 sidebarSelection = target
    //             }
    //         }
    //     )
    // }
    @ViewBuilder
    var pathBarPane: some View {
        // V4.36.x: 工具栏筛选按钮激活时显示 chip 行
        //   仅 filterState.isActive 时返回 ActiveFiltersBar（内部 EmptyView 早返）
        //   V3.5.17 PathBar 已被本组件"复活"——新的筛选状态可视化
        ActiveFiltersBar(
            filterState: bindableModel.filterState,
            allFolders: folders,
            allTags: allTags
        )
    }

    // V3.6.32: 恢复到 V3.6.27 顶层加 .boxSelectionGesture 模式
    // V6.17.0: 矩形圈选 gesture 移到 PhotoGridView 内部 (cell frames 同坐标系)
    //   mainSplitPane 不再挂 gesture, 也不挂 overlay (overlay 还在用 mainSplitPane 旧坐标,
    //   跟 photoGrid 内部 rect 略差; V1 接受, 后续 V2 polish 把 overlay 也搬进去)
    var mainSplitPane: some View {
        // V6.95.1 (Part 6): 删 showDetail 接线 — MainSplitView 已无 Detail 列
        MainSplitView(
            isDropTargeted: $isDropTargeted,
            isBoxSelecting: $isBoxSelecting,
            onDrop: { providers in model.importVM.handleDrop(providers: providers) },
            toolbarActions: ToolbarActions(
                onImport: { model.importVM.startImport() },
                onExport: { model.grid.batchExport() },
                // V6.95.1 part 6 follow-up-10: 删除按钮 immersive-aware
                //   沉浸式期间: 调 model.immersiveDelete(photo: model.grid.immersivePhoto!) — 用 currentPhoto
                //   平时: 调 model.grid.handleDelete() — 走 batch / single delete 逻辑
                onDelete: {
                    if let photo = model.grid.immersivePhoto {
                        model.immersiveDelete(photo: photo)
                    } else {
                        model.grid.handleDelete()
                    }
                },
                onQuickLook: {
                    // V6.95.1 part 6 follow-up-10: 快速查看 immersive-aware — 沉浸式期间已经是 immersive, 重复进入没意义
                    if model.grid.immersivePhoto == nil {
                        model.grid.enterImmersiveFromSelection()
                    }
                },
                onToggleFilter: { model.grid.resetFilters() },
                onToggleSortDirection: { model.toggleSortDirection() },
                // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
                //   onShare: 弹 NSSharingServicePicker — 走 NotificationCenter.post(.shareRequested)
                //     ContentView +Lifecycle 已经在 .onReceive(NotificationCenter .shareRequested) 监听,直接 post 即可
                //   onFavorite: 把选中照片评分设为 5 (Photo.isFavoriteComputed 语义: rating >= 5 = 收藏)
                //     跟 sidebar "喜欢" 段一致 — 评分 5 星自动归入"喜欢"
                //     再次点击 = 把评分回 0 (toggle 行为跟 menu 一致)
                //   onImportCancel: 取消当前 import task (P0-3, Photos 真版进度条 X 取消)
                onShare: { NotificationCenter.default.post(name: .shareRequested, object: nil) },
                onFavorite: {
                    // Toggle: 当前选中如果有未收藏的 → 全部设为 5;否则全部设为 0
                    let photos = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos)
                    let allFavorited = !photos.isEmpty && photos.allSatisfy { $0.isFavoriteComputed }
                    model.grid.batchSetRating(allFavorited ? 0 : 5)
                },
                onImportCancel: { model.importVM.cancelImport() },
                // V6.96.15 (P0-3): moreMenuSection 3 callback — 走 model.grid.rotateSelected
                //   rotateSelected 已存在 (V6.22.1 P2 #2), 复用
                //   toolbar ... 菜单: 已有 selection,直接 rotate 整 selection
                //   reveal in finder: NSWorkspace.activateFileViewerSelecting — 跟 V6.95.35 沉浸式 Finder button 同源
                onRotateLeft: { model.grid.rotateSelected(clockwise: false) },
                onRotateRight: { model.grid.rotateSelected(clockwise: true) },
                onRevealInFinder: {
                    let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map { $0.fileURL }
                    if !urls.isEmpty {
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                    }
                },
                // V6.96.15 (P0-3) + mainlayoutview hotfix (本 commit): 标注 callback
                //   onMarkup: post .markupRequested notification → ContentView +Lifecycle .onReceive 监听
                //     → model.grid.showingMarkupSheet = true → MarkupSheet 弹
                //   跟 V6.94.1 Edit menu ⌘M 同源 — 单 source of truth 走 notification 桥
                onMarkup: { NotificationCenter.default.post(name: .markupRequested, object: nil) },
                // V6.96.17 (P0-2): back/forward navigation callbacks
                //   onBack: 调 model.goBack() — 弹 backStack, 推当前到 forwardStack
                //   onForward: 调 model.goForward() — 弹 forwardStack, 推当前到 backStack
                //   goBack/goForward 内部不动 sidebarSelection 之外的 state
                onBack: { model.goBack() },
                onForward: { model.goForward() }
                // V6.74.5: 删 onToggleDetail 注入 — ⓘ 按钮从 toolbar 撤掉, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
            ),
            // V6.95.16.8-9: 删 floatingToolbar 调用 (init 参数 + ContentView 调用)
            //   MainSplitView.floatingToolbar 用默认 false (改 @AppStorage 内部读)
            searchText: Bindable(model.grid).searchText,
            sortOption: bindableGrid.sortOption,
            viewMode: Bindable(model).viewMode,
            // V6.79: toolbar slider 绑 settings.thumbnailSize (持久化)
            //   let settings: UserSettings 不是 @Bindable, 不能 $settings.thumbnailSize, 手动 Binding
            //   SettingsView slider 已删 (V6.79.2), toolbar 唯一入口
            thumbnailSize: Binding(
                get: { settings.thumbnailSize },
                set: { settings.thumbnailSize = $0 }
            ),
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            // V6.95.1 part 6 follow-up-10: 沉浸式期间 toolbar 删除按钮改为可用
            //   之前 follow-up-8 强制 selectionEmpty=true 让按钮变灰 — 用户希望 immersive 期间删除按钮可用
            //   修复: selectionEmpty / selectionSingle 改回原行为 (只读 grid.selection, 不在 immersive 期间强制禁用)
            //   删除按钮在 immersive 期间可用, 触发 onDelete 走 immersiveDelete(currentPhoto) — 详见 toolbarActions.onDelete
            selectionEmpty: Binding(
                get: { model.grid.selection.selectedIDs.isEmpty },
                set: { _ in }
            ),
            selectionSingle: Binding(
                get: { model.grid.selection.selectedIDs.count == 1 },
                set: { _ in }
            ),
            // V6.96.17 (P0-2): navigation history canGoBack/canGoForward — toolbar back/forward button 的 disabled 状态
            //   之前 V6.96.17 (P0-2) 加 init params + struct 字段, 但 ContentView 调用方漏注入
            //   Xcode 16 编译报 "Extra arguments at positions #11, #12, #13 in call" (MainSplitView.swift:345)
            //   修: 加 canGoBack / canGoForward binding — 读 model.backStack.isEmpty / forwardStack.isEmpty
            canGoBack: Binding(
                get: { !model.backStack.isEmpty },
                set: { _ in }
            ),
            canGoForward: Binding(
                get: { !model.forwardStack.isEmpty },
                set: { _ in }
            ),
            // V6.95.51 (P3 修): 用 ImportProgress.fraction 真源, 替 ContentView 外重复算
            //   之前: Double(p.current) / Double(max(p.total, 1)) — 跟 fraction 行为等价 (total=0 都返 0)
            //   但: 业务逻辑应在 ImportProgress 内部封装, ContentView 不该知道 current/total 字段
            //   修: fraction 是 ImportProgress 真源, 调用方读 .fraction 即可
            //   删 1 行重复代码, 改 1 行 .fraction 调用
            importProgress: Binding(get: {
                model.importVM.importProgress?.fraction ?? 0.0
            }, set: { _ in }),
            recentSearches: Binding(get: { model.grid.recentSearches }, set: { model.grid.recentSearches = $0 }),
            // V6.74.4: 搜索提交时记录最近搜索 — Photos 范式 (回车 / 失焦)
            onSearchSubmit: { model.grid.recordRecentSearch($0) },
            allFolders: folders,
            allTags: allTags,
            // V6.95.16.8: 删 floatingToolbar 调用 — MainSplitView 用默认 false
            //   原因: V6.95.12 加 floatingToolbar 参数后, ContentView 调用一直 build 错
            //     (V6.95.16.2/.3/.4/.5/.6/.7 连续 6 个 hotfix 都修不好)
            //   swift 编译器在 generic struct init 上对 @ViewBuilder 闭包命名调用有特殊处理
            //   方案: 删 floatingToolbar 调用 → MainSplitView 用默认 false
            //   SettingsView 浮动 toolbar 联动: 改走 @AppStorage("floatingToolbar") 让 MainSplitView 内部直接读
            //   (后续 V-5 P2 或单独 hotfix 实施)
            sidebar: { sidebarPane },
            center: { gridPane }
        )
        // V6.17.0.2: overlay 搬进 photoGrid — rect 跟 overlay 同 space (photoGrid),
        //   视觉精准跟手 (用户报告 V6.17.0.1 矩形不跟手就是这里)
        // V6.38.2 (Phase 2): SelectionMiniToolbar .overlay(alignment: .top) 移除
        //   之前: 浮在 mainSplitPane 顶层 — 不占 layout, 跟 grid 内容重叠
        //   现在: 嵌到 gridPane 顶部 VStack (line 637 附近), layout shift 自动让 grid 下移
        // V6.74.6: 删 .overlay marquee hint block + 4 个 .animation
        //   圈选 (marquee select) 用户已知, hint 浮层反而干扰 grid 浏览 — 撤掉
        //   .animation value 三处 (allPhotos.isEmpty / isMultiSelect / selection.isEmpty) hint 用过, 删
    }

    var sidebarPane: some View {
        SidebarView(
            selection: bindableModel.sidebarSelection,
            photoSelection: bindableGrid.selection,
            // V4.0.0.6: 缩放 + 排序搬到侧栏顶部（"视图控制中心"）
            // V6.28: thumbnailSize/sortOption 在 grid
            thumbnailSize: bindableGrid.thumbnailSize,
            sortOption: bindableGrid.sortOption,
            // P4.1.1: 注入 model 让 sidebar 触发 smart folder 创建 sheet
            model: model,
            // V6.10: 注入 undoManager 让拖到 folder 注册 undo (跟 batchMove 模式一致)
            undoManager: model.undoManager
            // V4.1.0f: 移除 showSidebar binding（hide 按钮完全搬回主工具栏）
        )
    }

    // V4.36.6: 中间列根据 viewMode 切换 3 视图
    //   旧版 gridPane 只返回 PhotoGridPane, viewMode 在 popover 切换无效
    //   新版 switch viewMode → 3 个 Pane 之一, 都用 visiblePhotos (PhotoStats.filtered)
    //   共享 filter helper 保证 3 视图显示完全一致的内容
    // V6.31.1: 加 transition modifier — view mode 切换 crossfade + scale 0.95→1 (Photos.app 范式)
    //   配合 .animation(value: viewMode) 让 transition 真触发
    @ViewBuilder
    var gridPane: some View {
        // V6.31.1: 包 Group → switch 多 view 转 single view, 上面 .transition / .animation 修饰才能作用
        // V6.71 (取消 ContextualSelectionBar): 删 gridPane 顶部 VStack + 44pt contextual bar
        //   之前: 选中时 grid 顶部滑出 44pt contextual bar (Tag/Move/Rename/Export/Delete)
        //   现在: 主 toolbar move/export/delete items 在 selected 时 enable (V6.66 已加)
        //         Tag 通过右键 cell submenu 触发 (V6.29.3 已加 manageTags)
        //         StatusBar 强化显示 "已选 N 张" (V6.71) — Photos 真版底栏对齐
        //   视觉: 选中 0→1 无 layout shift (grid 不下移), 内容区变大 ~7%
        Group {
            switch model.viewMode {
            case .grid:
                PhotoGridPane(
                    // V6.28: selection 在 grid
                    // V6.28: selection 在 grid
                    selection: bindableGrid.selection,
                    folder: model.grid.currentFolder,
                    tag: model.grid.currentTag,
                    searchText: model.grid.searchText,
                    // V5.8: 砍 filterFavorites
                    filterUnfiled: model.grid.filterUnfiled,
                    filterDuplicates: model.grid.filterDuplicates,
                    filterRecent7Days: model.grid.filterRecent7Days,
                    filterLargeFiles: model.grid.filterLargeFiles,
                    filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                retentionDays: model.settings.trashRetentionDays,
                thumbnailSize: model.grid.thumbnailSize,
                // V5.17: 缩略图布局模式 3 选项（方格 / 按比例 / 按比例满行）
                //   透传到 PhotoGridView.masonryRowsView 决定 uniformWidth/stretchLastRow
                layoutMode: model.layoutMode,
                sortOption: model.grid.sortOption,
                // V5.60-6 启动恢复 + V5.61-1 auto-save——PhotoGridView 双向读写 model
                scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                // V4.36.6: visiblePhotos 改 computed property, 此 callback 不再需要
                //   保留参数避免破坏 PhotoGridPane 签名——传 noop
                // V6.95.53 (V-7 P2 perf 2): 不再 noop — 加增量预热
                //   4 处 hook (onAppear / filterChange / reorderChange / gridModelDidChange) 都触发
                //   重复调 0 浪费: warmup 内部查 ThumbnailCache, 命中立即返回
                //   取 visible 前 50 张 (跟启动 warmup 一致, 大库不爆内存)
                //   .background priority 不抢主线程
                onVisiblePhotosChange: { photos in
                    Task(priority: .background) {
                        let urls = Array(photos.prefix(50)).map { $0.fileURL }
                        guard !urls.isEmpty else { return }
                        await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: 600)
                    }
                },
                onImport: { model.importVM.startImport() },
                onBatchDelete: { model.grid.showingBatchDeleteConfirm = true },
                onClearMultiSelect: { model.grid.selection = .empty },
                // V6.22.1 (P2 #2): 旋转回调 — cell → pane → grid view 透传, 最终调 model.grid.rotateSelected
                //   单 cell 右键 rotate (cell menu) — ContentView 先把 selection 设成单选这张图, 再 rotate
                onRotate: { photo, clockwise in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.rotateSelected(clockwise: clockwise)
                },
                // V6.94.1 (P0 #3): 标注回调 — 走 NotificationCenter.markupRequested (跟 Edit menu ⌘M 同源)
                //   ContentView 在 .onReceive 监听 → model.grid.showingMarkupSheet = true
                //   MarkupSheet 弹 → 选中 1 张图时启用 (resolvedSingle), 0/多张图走 toast 提示
                onMarkup: {
                    NotificationCenter.default.post(name: .markupRequested, object: nil)
                },
                onDoubleTap: { handlePhotoDoubleTap($0) },
                onClearFilters: { model.grid.resetFilters() },
                onExportComplete: { count in
                    model.showToast(Copy.exported(count), type: .success)
                },
                // V5.39.7: 重排回调——no-op (PhotoGridView 内部 @State trigger 已处理刷新)
                //   透传 onReorder 闭包到 cell → 调时增 reorderRefreshTrigger → .onChange → recomputePhotos
                //   ContentView 不需要做事, 闭包仅用于保持 chain 类型一致
                onReorder: {},
                // V5.61-1: .scrollPosition(id:) onChange 写回 model.grid (UserDefaults 持久化)
                onScrollAnchorChange: { newID in model.grid.scrollAnchorPhotoID = newID },
                // V6.17.0: 矩形圈选 state 透传到 PhotoGridView (跟 init 参数顺序对齐)
                //   PhotoGridView 内部 photoGrid 的 GeometryReader 算 cell frames,
                //   gesture 挂 photoGrid, 跟 cell frames 同坐标系
                isMarqueeActive: isMarqueeActiveBinding,
                marqueeRect: marqueeRectBinding,
                marqueeCursorPoint: marqueeCursorPointBinding
            )
        case .list:
            // V5.60-3: 合并 PhotoListPane + PhotoTimelinePane → PhotoListOrTimelinePane
            //   1 个 Pane + kind 路由替代 2 个 Pane——节省 88 行
            // V6.28: grid 业务走 model.grid
            PhotoListOrTimelinePane(
                selection: bindableGrid.selection,
                folder: model.grid.currentFolder,
                tag: model.grid.currentTag,
                searchText: model.grid.searchText,
                // V5.8: 砍 filterFavorites
                filterUnfiled: model.grid.filterUnfiled,
                filterDuplicates: model.grid.filterDuplicates,
                filterRecent7Days: model.grid.filterRecent7Days,
                filterLargeFiles: model.grid.filterLargeFiles,
                filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维（签名一致；本视图不实际用）
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                sortOption: model.grid.sortOption,
                photos: model.grid.visiblePhotos,
                kind: .list,
                onTap: { model.grid.handleTap($0) },
                onDoubleTap: { handlePhotoDoubleTap($0) }
            )
        case .timeline:
            PhotoListOrTimelinePane(
                selection: bindableGrid.selection,
                folder: model.grid.currentFolder,
                tag: model.grid.currentTag,
                searchText: model.grid.searchText,
                // V5.8: 砍 filterFavorites
                filterUnfiled: model.grid.filterUnfiled,
                filterDuplicates: model.grid.filterDuplicates,
                filterRecent7Days: model.grid.filterRecent7Days,
                filterLargeFiles: model.grid.filterLargeFiles,
                filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维（签名一致；本视图不实际用）
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                sortOption: model.grid.sortOption,
                photos: model.grid.visiblePhotos,
                kind: .timeline,
                onTap: { model.grid.handleTap($0) },
                onDoubleTap: { handlePhotoDoubleTap($0) }
            )
            }
        }
        // V6.31.1: view mode 切换过渡 — crossfade + scale 0.95→1 (Photos.app 范式)
        //   .transition 只在 view 出现/消失时触发, 配合 .animation(value: viewMode) 让 SwiftUI 跑 transition
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .animation(Animations.standard, value: model.viewMode)
    }
    }
}
