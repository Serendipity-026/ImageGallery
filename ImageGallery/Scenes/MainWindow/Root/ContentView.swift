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
import os  // V6.427: Logger.app

struct ContentView: View {
    // V6.77.2: 删 9 个 read+set 业务 state proxy — caller 直读 model.X / $model.X
    //   - selection (Grid, V3.6.52)
    //   - searchText (Grid, V4.36.x)
    //   - thumbnailSize (Grid, V3.5.x)
    //   - viewMode (Core, V3.6.13)
    //   - newFolderName (Grid, V6.28)
    //   - immersivePhoto / immersiveIndex (Grid, V6.28)
    //   - showSidebar (Settings, V5.59-2)
    //   - showDetail (Settings, V5.59-2, V6.95.1 Part 6 移除接线但 settings 字段保留)
    //   - inline setter 路径 (10+ 处):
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
    // V6.180.2: @State var 自动出 $X binding, 替代手写 Binding(get/set) computed
    //   跟 V6.180.1 ContentView+MainSplitPane Bindable(settings) 范式一致
    var isMarqueeActiveBinding: Binding<Bool> { $isBoxSelecting }
    var marqueeRectBinding: Binding<CGRect?> { $boxSelectionRect }
    // V6.95.50 (P0-B): cursor point binding 透传
    var marqueeCursorPointBinding: Binding<CGPoint?> { $marqueeCursorPoint }

    // 拖拽状态
    @State var isDropTargeted = false

    @State var photoDetailCommands = PhotoDetailCommandTokens()
    @FocusState var isSearchFocused: Bool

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
    @State var hasPurgedExpiredTrash = false

    // V6.22.3 (P2 #10): Onboarding sheet 状态 — 通过 .sheet(isPresented:) 直接读 model.settings.hasSeenOnboarding
    //   V6.67 (Q5 dead code 二次清理): 删 showingOnboarding computed property
    //   之前: 8 行死代码 (private getter + dummy setter), 0 caller since V6.22.3
    //   现在: 直接 model.settings.hasSeenOnboarding in .sheet(isPresented:)

    // V4.11.0: 存储不可写错误（nil = 正常）
    //   onAppear 调 PhotoStorage.verifyStorage()——失败时填错误消息，detail panel 显示错误态
    // V6.77.0: 删 storageErrorMessage proxy — caller 直读 model.storageErrorMessage

    // 旧预览 controller 已移除, 统一走沉浸式查看

    // V6.74.2: 删 titlebarAccessory proxy + syncTitlebarAccessory helper — TitlebarAccessoryController 整文件删
    //   ⓘ 按钮已迁 MainSplitView SwiftUI .toolbar .primaryAction (V6.74.1), 不再需要 AppKit 桥接

    // V6.80: 删 V4.20.0/V4.21.0 rollback 注释块 — 全 codebase 0 处 .glassEffect, 死注释清理
    //   V4.18 试过 .glassEffect(.regular) 在 SidebarView/DetailView 4 处, V4.21 因 macOS 26 单 view
    //   视觉副作用未消除全 rollback. V6.80 保守路径: toolbar 走 .regularMaterial (Apple standard,
    //   macOS 14-25 stable), macOS 26 Liquid Glass .glass 待 V6.81+ 实施 + 截图验收
    //   SidebarView/DetailView 维持 V4.21 rollback 状态 (避免 outline 风险)

    /// currentVisibleURLs 已移除, 沉浸式查看不需要 URL 列表
    ///   保留 visiblePhotos + fileURL 在 Photo 数据模型, 这里不再展开

    // 当前选中的强调色（从 accentColorID 解析）

    // V6.77.2: 删 toastQueue / toastTask proxy — caller 直读 model.X
    //   后续 V6.78+ 可考虑把 toastTask 也搬到 model (UI 状态管理)

    // SwiftData：获取所有图片（用于状态栏显示总数）
    // V6.297.4 (P2 polish — SwiftData 性能): 加 sort 跟 PhotoGridView 一致
    //   之前: @Query var allPhotos: [Photo] — 无 sort (swiftdata-query-audit sort_divergence)
    //   现在: @Query(sort: \Photo.importedAt, order: .reverse) — 跟 PhotoGridView 走同 sort key
    //   收益: SwiftData 内部可走 query plan 优化, 避免每次 fetch 重新 order
    //   行为 0 改 (只用于 .count, 顺序无关紧要 — 但 sort key 跟 PhotoGridView 一致更高效)
    @Query(sort: StandardSortDescriptors.photoByImportedDesc) var allPhotos: [Photo]
    @Query(sort: StandardSortDescriptors.folderByUserOrder) var folders: [Folder]
    @Query(sort: StandardSortDescriptors.tagByUserOrder) var allTags: [Tag]
    // P4.1.1: smartFolders @Query — 跟 allPhotos/folders/allTags 同模式, 推 model.smartFoldersCache
    @Query(sort: StandardSortDescriptors.smartFolderByUserOrder) var smartFolders: [SmartFolder]

    // SwiftData 上下文
    @Environment(\.modelContext) var modelContext

    // V5.59-2: 接收 ImageGalleryApp 注入的 sharedSettings 引用
    //   ContentView/menu/SettingsView 共享同一 UserSettings 实例
    let settings: UserSettings

    // V5.52-1: ContentViewModel 业务模型——@Observable class
    //   V5.52-3 之后非 Optional——.task 里注入 modelContext
    //   V5.59-1: init 接受 settings (与 let settings 共享同一引用)
    @State var model: ContentViewModel

    /// V5.59-2: init 从 ImageGalleryApp 传 settings 引用
    ///   model 与 menu/SettingsView 共享同一 UserSettings 实例
    /// V6.288 (P0 真根因 fix): init 接受 modelContext 参数
    ///   之前 V5.52-3: modelContext 在 ContentView 内是 @Environment, init 拿不到, 只能 .task 注入
    ///   V6.287 用户 log: .task 在 ContentView 首次 attach (NSOpenPanel.runModal 后) 不触发
    ///   修法: ImageGalleryApp 传 modelContainer.mainContext, ContentViewModel.init 阶段就注入
    ///   0 业务改动, 0 调用方失败 (ImageGalleryApp+Body 是唯一 caller, 同步改)
    init(settings: UserSettings, modelContext: ModelContext) {
        self.settings = settings
        self._model = State(initialValue: ContentViewModel(settings: settings, modelContext: modelContext))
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
    var body: some View {
        // V6.166.19 (P0 fix, 2026-07-06): 同步推 model.grid cache (sidebar libraryStats 依赖)
        //   ContentView 持有 @Query allPhotos/folders/allTags/smartFolders, body 求值时将这些 raw 推 model.grid
        //   @ObservationIgnored 字段不触发 SwiftUI observation, 但 PhotoGridView 用 own @Query 作 source (V6.166.19)
        //   跟这里 push cache 0 时序依赖 — PhotoGridView 不再依赖 ContentView.body 顶部 push 时机.
        //   删 V6.166.18 NotificationCenter.default.post (早 post 在 child view subscribe publisher 之前, publisher 冷启动丢消息, 实际 0 效用)
        // V6.458 旧链 (init sync + sync post 4 重保险) 在 V6.166.19 已彻底回滚 — 见 PhotoGridView.swift V6.166.19 注释
        let _ = (model.grid.allPhotos = allPhotos, model.grid.folders = folders, model.grid.allTags = allTags, model.grid.smartFoldersCache = smartFolders)
        return bodyContent
            // V6.P4.2 (Phase 4 import 打磨, 2026-07-07): import 时 NSWindow title 显示进度
            //   范式: macOS 真版 (Mail.app download count / Photos import count / Transfer 进度) 在 window title 显示进度
            //         — 用户切到其他 app 仍能看到 (notification 区域可能错过)
            //   实现: ContentView body 顶层挂 .onChange(of: importProgress), 写 NSApp.mainWindow?.title
            //         importProgress nil → 还原原 title; 非 nil → 显示 "ImageGallery — 导入中 X/Y (N%)"
            //   视觉: 跟 macOS Sonoma+ 真版 Finder 传输窗口 title 一致
            //   0 业务改动: 仅视图层视觉, 不影响 import 逻辑
            .onChange(of: model.importVM.importProgress) { _, newProgress in
                guard let window = NSApp.mainWindow else { return }
                if let p = newProgress {
                    // V6.P4.2: 进度 0 → 标题 "导入中…"; 有数 → "导入中 X/Y (Z%)"
                    let percent = Int(p.fraction * 100)
                    let title = p.total > 0
                        ? "ImageGallery — 导入中 \(p.current)/\(p.total) (\(percent)%)"
                        : "ImageGallery — 导入中…"
                    window.title = title
                } else {
                    // 导入完成 / 失败 / 取消 — 还原原 title (依赖 WindowGroup 默认)
                    window.title = "ImageGallery"
                }
            }
    }
}


// V6.288 (P0 真根因 fix): preview 阶段 modelContainer 不在, 用 default ModelContext(inMemory: true) 兜底
// V6.297.2 (P2 polish): try! 是 SwiftUI #Preview 宏的硬约束 — preview 阶段无法 catch (compiler 限制)
//   行为 0 改 (preview 仅 Xcode Canvas 用, 不入 production binary)
//   swift6-mode-scan 报 MED, 但 #Preview 宏无法 do/catch, 保留 try! 是 Apple 官方范式
// V6.321 (业务 bug 复审): 补加 access-scan 行级豁免 — V6.297.2 注释决议豁免, 当时漏加豁免注释
//   access-scan 仍报 MED force_unwrap
//   跟 PhotoGridView+Preview.swift:15 / BatchRenameSheet.swift:161 同范式
// access-scan: ignore force_unwrap V6.297.2 Preview 范式 — #Preview 宏内 try! ModelContainer idiomatic, 失败 Preview 不渲染 (vs app 崩), dev-only 副作用
#Preview {
    let previewContainer = try! ModelContainer(for: Schema(versionedSchema: ImageGallerySchemaV2.self), configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
    ContentView(settings: UserSettings(), modelContext: previewContainer.mainContext)
        .frame(width: 1000, height: 700)
}
