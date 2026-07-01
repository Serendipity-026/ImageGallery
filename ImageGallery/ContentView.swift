//
//  ContentView.swift
//  ImageGallery
//
//  主视图。整体布局：顶部工具栏 / 三栏布局 / 底部状态栏。
//  状态管理：选中、侧边栏、搜索、缩略图大小、可见列表、导入进度、多选。
//  支持：拖拽导入、Delete 键删除、方向键切换图片、启动记忆、导入进度。
//  多选：⌘+点击加选、⇧+点击范围选择、⌘+A 全选、⌥+拖动框选、Esc 取消。
//
//  V3.6.52: 重构选中状态——3 @State (selectedPhoto/selectedIDs/lastSelectedID) 合并为
//  1 @State<SelectionState>；`selectedPhoto: Photo?` 改为 computed（从
//  selection.singleSelectedID + visiblePhotos 派生）；5+ 处 `selectedIDs = []; selectedPhoto = nil`
//  收成 1 行 `selection = .empty`；5+ 处 `visiblePhotos.filter { selectedIDs.contains($0.id) }`
//  收成 1 行 `selection.selectedPhotos(in: model.visiblePhotos)`；3 个 O(n) lookup
//  (selectedPhoto/model.singleSelectedPhoto/model.currentIndex) 合并为 1 个 `model.resolvedSingle`。
//
//  V6.124 (R-13 a11y P0-c): 加 1 a11y modifier (整体 app-level landmark)
//    .accessibilityLabel(Copy.a11yAppLabel) + 配合 L210 .navigationTitle(model.grid.currentViewTitle)
//    VoiceOver 进 app 朗读 "图库, 全部, 标题" 1 次, 然后能 focus 到 toolbar / grid / detail
//    跟 V6.122 PhotoGridView V6.123 DetailView 整体 landmark 同 pattern
//    V6.121 P0-c 写的 ".navigationTitle 同步" 已经存在 (L210) — 不需要重复
//    0 业务逻辑改动
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    // V6.77.2: 删 9 个 read+set 业务 state proxy — caller 直读 model.X / \$model.X
    //   - selection (Grid, V3.6.52)
    //   - searchText (Grid, V4.36.x)
    //   - thumbnailSize (Grid, V3.5.x)
    //   - viewMode (Core, V3.6.13)
    //   - newFolderName (Grid, V6.28)
    //   - immersivePhoto / immersiveIndex (Grid, V6.28)
    //   - showSidebar (Settings, V5.59-2)
    //   - showDetail (Settings, V5.59-2, V6.95.1 Part 6 移除接线但 settings 字段保留)
    //   inline setter 路径 (10+ 处):
    //     `selection = .empty` → `model.grid.selection = .empty`
    //     `searchText = X` → `model.grid.searchText = X`
    //     `showSidebar.toggle()` → `model.settings.showSidebar.toggle()`
    //   Binding caller 用 Bindable(model.grid).X / Bindable(model.settings).X
    //
    // V3.6.52 注释保留 — 图片选中唯一真相源仍是 model.grid.selection
    // V5.52-3 注释保留 — 22 @State 搬到 ContentViewModel (V6.77 删完最后一个 get/set proxy)

    @State var isBoxSelecting = false
    // V3.7.1: 框选进行中的 rect (caller 持有, BoxSelectionGesture 写)
    //   用于 overlay 显示 2pt accent border + "已选 N 张" floating label
    @State var boxSelectionRect: CGRect? = nil
    // V6.95.50 (P0-B): cursor point — badge 跟随
    @State var marqueeCursorPoint: CGPoint? = nil
    // V6.17.0: 改名 isBoxSelecting → isMarqueeActive (真矩形圈选, 不是简化 "全选可见")
    //   state 留在 ContentView (overlay + selection binding 都要), 但 gesture 移到 PhotoGridView
    //   通过 binding 透传 — cell frames 在 photoGrid-local 算, gesture 也挂那, hit test 对得上
    private var isMarqueeActiveBinding: Binding<Bool> {
        Binding(get: { isBoxSelecting }, set: { isBoxSelecting = $0 })
    }
    private var marqueeRectBinding: Binding<CGRect?> {
        Binding(get: { boxSelectionRect }, set: { boxSelectionRect = $0 })
    }
    // V6.95.50 (P0-B): cursor point binding 透传
    private var marqueeCursorPointBinding: Binding<CGPoint?> {
        Binding(get: { marqueeCursorPoint }, set: { marqueeCursorPoint = $0 })
    }

    // 拖拽状态
    @State var isDropTargeted = false

    // 批量移动
    // （showingBatchMoveSheet 已移除：批量移动流程当前在 PhotoGridView 内联实现，
    //   该状态从未被读。如未来要重新走 sheet 流程再加回。）

    // V4.13.0: 撤回 V3.5.18 旧 @State showSettings——⌘, 现在走 Settings scene
    //   独立 Preferences 窗口（macOS 标准），不再需要 ContentView sheet 状态
    // V5.59-2: 删 @AppStorage accentColorID, 内部仅由 model.accentColor (computed) 消费

    // V6.77.0: 删 retentionDays proxy — caller 直读 model.settings.trashRetentionDays

    // V3.6.22: 应用外观（默认跟随系统）
    // V5.59-2: 删 @AppStorage appearanceModeRaw, model.appearanceMode computed 走 model.appearanceMode

    // V3.6 NEW: 启动时清理过期回收站项的"只跑一次"标记
    // ContentView 可能多次出现（开关窗口、切 sidebar），用 flag 避免重复清理
    @State private var hasPurgedExpiredTrash = false

    // V6.22.3 (P2 #10): Onboarding sheet 状态 — 通过 .sheet(isPresented:) 直接读 model.settings.hasSeenOnboarding
    //   V6.67 (Q5 dead code 二次清理): 删 showingOnboarding computed property
    //   之前: 8 行死代码 (private getter + dummy setter), 0 caller since V6.22.3
    //   现在: 直接 model.settings.hasSeenOnboarding in .sheet(isPresented:)

    // V4.11.0: 存储不可写错误（nil = 正常）
    //   onAppear 调 PhotoStorage.verifyStorage()——失败时填错误消息，detail panel 显示错误态
    // V6.77.0: 删 storageErrorMessage proxy — caller 直读 model.storageErrorMessage

    // V4.12.0 删: QuickLookPreviewController (@State) 整段——V5.42 走 ImmersivePhotoView, 不再需要
    // V5.42 替代: showQuickLook() 调 enterImmersiveFromSelection() 走系统 ImmersivePhotoView

    // V6.74.2: 删 titlebarAccessory proxy + syncTitlebarAccessory helper — TitlebarAccessoryController 整文件删
    //   ⓘ 按钮已迁 MainSplitView SwiftUI .toolbar .primaryAction (V6.74.1), 不再需要 AppKit 桥接

    // V6.80: 删 V4.20.0/V4.21.0 rollback 注释块 — 全 codebase 0 处 .glassEffect, 死注释清理
    //   V4.18 试过 .glassEffect(.regular) 在 SidebarView/DetailView 4 处, V4.21 因 macOS 26 单 view
    //   视觉副作用未消除全 rollback. V6.80 保守路径: toolbar 走 .regularMaterial (Apple standard,
    //   macOS 14-25 stable), macOS 26 Liquid Glass .glass 待 V6.81+ 实施 + 截图验收
    //   SidebarView/DetailView 维持 V4.21 rollback 状态 (避免 outline 风险)

    /// V4.12.0 删: currentVisibleURLs (URL 列表)——V5.42 不再走 QLPreviewPanel
    ///   showQuickLook 直接调 enterImmersiveFromSelection, 不需要 URL 列表
    ///   保留 visiblePhotos + fileURL 在 Photo 数据模型, 这里不再展开

    // 当前选中的强调色（从 accentColorID 解析）

    // V6.77.2: 删 toastQueue / toastTask proxy — caller 直读 model.X
    //   后续 V6.78+ 可考虑把 toastTask 也搬到 model (UI 状态管理)

    // SwiftData：获取所有图片（用于状态栏显示总数）
    @Query private var allPhotos: [Photo]
    @Query(sort: \Folder.createdAt, order: .forward) var folders: [Folder]
    @Query(sort: \Tag.createdAt, order: .forward) var allTags: [Tag]
    // P4.1.1: smartFolders @Query — 跟 allPhotos/folders/allTags 同模式, 推 model.smartFoldersCache
    @Query(sort: \SmartFolder.order, order: .forward) private var smartFolders: [SmartFolder]

    // SwiftData 上下文
    @Environment(\.modelContext) private var modelContext

    // V5.59-2: 接收 ImageGalleryApp 注入的 sharedSettings 引用
    //   ContentView/menu/SettingsView 共享同一 UserSettings 实例
    let settings: UserSettings

    // V5.52-1: ContentViewModel 业务模型——@Observable class
    //   V5.52-3 之后非 Optional——.task 里注入 modelContext
    //   V5.59-1: init 接受 settings (与 let settings 共享同一引用)
    @State var model: ContentViewModel

    /// V5.59-2: init 从 ImageGalleryApp 传 settings 引用
    ///   model 与 menu/SettingsView 共享同一 UserSettings 实例
    init(settings: UserSettings) {
        self.settings = settings
        self._model = State(initialValue: ContentViewModel(settings: settings))
    }

    // V6.76: 删 undoManager / layoutMode / sidebarColumnWidth / detailColumnWidth /
//   sidebarDragStartWidth / detailDragStartWidth 6 个 read-only proxy
//   caller 全部直读 model.X (无需 setter 包装)
//   19 个 get/set 业务 state proxy 保留 (跨边界 setter 需要包装, V6.77 再处理)

    // 启动记忆
    //   镜像 AppearanceMode Int-backed pattern
    //   @AppStorage 持久化 + computed 读写 + 透传给 ViewOptionsPopover/PhotoGridPane
    // V5.59-2: 删 @AppStorage storedLayoutModeRaw, layoutMode computed 走 model.layoutMode
    // V6.76: 删 layoutMode / sidebarColumnWidth / detailColumnWidth / sidebarDragStartWidth /
    //   detailDragStartWidth 5 个 read-only proxy — caller 全部直读 model.X (read-only, 0 setter 风险)
    // P3-9: 删 5 个 width const (sidebarMinWidth/sidebarMaxWidth/detailMinWidth/detailMaxWidth/contentMinWidth)
    //   V6.62 NavigationSplitView 改造 + V6.95.51 删 ColumnLayoutState + V6.95.1 (Part 6) 删主窗口 detail 列
    //   0 reader 跨全项目; MainSplitView L991 用 hardcoded 数字 (160/220/320)
    //   保留: 注释 history (V4.35.x 修复 / V6.76 注释) — 业务背景未来 reader 可见

    // 当前的筛选条件

    // V5.8: 砍 filterFavorites property——V5.7 砍 .favorites 侧边栏后此 property 永远 false
    //   用户想看"收藏"改走筛选 popover (评分 ≥ 5)


    // 派生属性——全部 proxy 到 model

    // V3.5.6 Finder 化: 总占用空间格式化

    // V4.2.0 P0❸: navigationTitle

    // V4.2.0 P0❸: subtitle——"N 张 · X MB"

    // V4.4.8: toolbar 搜索框左 padding

    // V3.5.19: 当前选中图片总大小

    // V3.6: 回收站 count + size

    // V3.6.15: 重复图 group / purgeable count / size

    // V3.5.17: 把 6 个宽度 state vars + 4 个约束 + 2 个 AppStorage 钩子打包
    // V5.52-4: state vars 都走 model, 这里用 constants from model
    // V5.60-5: 尝试抽到 ContentView+ColumnLayout.swift extension 失败——`private var model` 跨文件不可见
    // V6.158: V6.100.0 抽 mainSplitPane 跨 file 同样踩这个坑, 9 member 改 private → internal (no modifier)
    //   修 L49 isBoxSelecting, L52 boxSelectionRect, L54 marqueeCursorPoint, L70 isDropTargeted,
    //   L121 folders, L122 allTags, L136 model, L295 bindableModel, L296 bindableGrid,
    //   L544 sidebarPane, L567 gridPane — ContentView+MainSplit.swift 跨 file 用得到
    //   跟 V6.154 MainSplitView 改 showingFilter/sortFieldRow internal 同 pattern
    //   撤回, 保留在 ContentView 内——20 行不值得做跨文件重构
    var body: some View { bodyContent }

    // V6.39.1: 双击行为 — 读 settings.appDoubleClickAction 决定走 immersive 或 NSWorkspace.open (QuickLook via Preview.app)
    //   默认 .immersive (跟 V6.39.0 之前完全兼容), 可选 .quickLook 让系统 Preview.app 打开
    private func handlePhotoDoubleTap(_ photo: Photo) {
        switch settings.appDoubleClickAction {
        case .immersive:
            model.grid.enterImmersive(photo)
        case .quickLook:
            // V6.39.1: NSWorkspace.open 在系统默认 app (Preview.app) 打开 — 简单可靠
            //   跟 macOS Finder 空格 Quick Look 行为一致 (Finder 用 QLPreviewPanel, app 跨进程时 Preview.app)
            //   关闭 Preview.app 自动回到 app
            NSWorkspace.shared.open(photo.fileURL)
        }
    }

    // V6.19.3 (P0 #13): 删 14 个 1-line forwarder (enqueueToast/scheduleDismiss/showToast/
    //   handleDelete/handleTap/goPrev/goNext/zoomIn/zoomOut/resetThumbnailSize/
    //   showQuickLook/titlebarAccessoryTooltip/purgeExpiredTrashOnStartup/startImport)——caller 走 model.X() 闭包
    //   保留: 全部注释 (业务背景, 未来 reader 看 V4.x 历史)

    // V5.42: 旧 QLPreviewPanel 实现删除（QuickLookPreviewController.swift + QuickLookBridge）
    // V6.19.0 (P0 #7): ⌘Y 走 Immersive (跟 Photos.app 一致), 不恢复 QLPreviewPanel

    // ─── 拖入导入 (V5.39.6 NEW) ───
    /// Finder 拖文件 / 文件夹到 grid 任何位置直接导入
    // V6.19.3 (P0 #13): 删 22 个 1-line forwarder (handleDropImport/runImportWithDuplicateCheck/
    //   confirmSkipDuplicates/confirmImportAllDuplicates/cancelDuplicateImport/importPhotos/
    //   handleDrop/clearSelectionOnFilterChange/deleteSinglePhoto/batchDelete/batchMove/batchAddTag/
    //   batchSetRating/batchExport/uniqueDestinationForBatchExport/performOnSelectedTrash/
    //   restoreSelectedFromTrash/permanentDeleteSelected/emptyTrash/keepNewestPerDuplicateGroup/
    //   serializeSelection/restoreSelection)——caller 走 model.X() 闭包
    //   保留: 全部业务注释
    //
    // V6.20.0 (code audit fix #2 + #10): 删 supportedImageExtensions static + expandFolders static
    //   两者都是死代码 (0 caller, ContentViewModel 已有同 signature 实现)
    //   expandFolders `Self.expandFolders(urls)` = 自己 → 无限递归, 任何未来 caller 直接 stack overflow
    //   拖入逻辑用 ImportViewModel.supportedImageExtensions / ImportViewModel.expandFolders (有 symlink 防护)
}

#Preview {
    ContentView(settings: UserSettings())
        .frame(width: 1000, height: 700)
}

// MARK: - V4.8.1: NSToolbar 桥接 extension (V5.51-6: 已抽到 Views/ContentView+ToolbarSync.swift; V6.105: 路径注释未变)

// MARK: - V4.10.0: window chrome + NSToolbar 桥接 extension (V5.51-7: 已抽到 Views/ContentView+WindowChrome.swift; V6.105: 路径注释未变)
