//
//  ContentView.swift
//  ImageGallery
//
//  主视图。整体布局：顶部工具栏 / 三栏布局 / 底部状态栏。
//  状态管理：选中、侧边栏、搜索、缩略图大小、可见列表、导入进度、多选。
//  支持：拖拽导入、Delete 键删除、方向键切换图片、启动记忆、导入进度。
//  多选：⌘+点击加选、⇧+点击范围选择、⌘+A 全选、Esc 取消。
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
//    跟主内容区和详情区整体 landmark 同 pattern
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

    // 拖拽状态
    @State var isDropTargeted = false

    @State var photoDetailCommands = PhotoDetailCommandTokens()
    @FocusState var isSearchFocused: Bool

    // ⌘, 走独立 Preferences 窗口（macOS 标准）

    // V3.6 NEW: 启动时清理过期回收站项的"只跑一次"标记
    // ContentView 可能多次出现（开关窗口、切 sidebar），用 flag 避免重复清理
    @State var hasPurgedExpiredTrash = false

    // Onboarding sheet 状态 — 通过 .sheet(isPresented:) 直接读 model.settings.hasSeenOnboarding

    // 存储不可写错误（nil = 正常）
    //   onAppear 调 PhotoStorage.verifyStorage()——失败时填错误消息，detail panel 显示错误态

    // 旧预览 controller 已移除, 统一走沉浸式查看

    /// currentVisibleURLs 已移除, 沉浸式查看不需要 URL 列表
    ///   保留 visiblePhotos + fileURL 在 Photo 数据模型, 这里不再展开

    // 当前选中的强调色（从 accentColorID 解析）

    // V6.77.2: 删 toastQueue / toastTask proxy — caller 直读 model.X
    //   后续 V6.78+ 可考虑把 toastTask 也搬到 model (UI 状态管理)

    // SwiftData：获取所有图片（用于状态栏显示总数）
    // V6.297.4 (P2 polish — SwiftData 性能): 加 sort
    //   之前: @Query var allPhotos: [Photo] — 无 sort (swiftdata-query-audit sort_divergence)
    //   现在: @Query(sort: \Photo.importedAt, order: .reverse)
    //   收益: SwiftData 内部可走 query plan 优化, 避免每次 fetch 重新 order
    //   行为 0 改 (只用于 .count, 顺序无关紧要)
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

    /// init 从 ImageGalleryApp 接 settings 引用 + modelContainer.mainContext,
    /// ContentView 与 menu/SettingsView 共享同一 UserSettings 实例.
    init(settings: UserSettings, modelContext: ModelContext) {
        self.settings = settings
        self._model = State(initialValue: ContentViewModel(settings: settings, modelContext: modelContext))
    }

    // 启动记忆
    //   镜像 AppearanceMode Int-backed pattern
    //   @AppStorage 持久化 + computed 读写
    // V5.59-2: 删 @AppStorage storedLayoutModeRaw, layoutMode computed 走 model.layoutMode
    // V6.76: 删 layoutMode / sidebarColumnWidth / detailColumnWidth / sidebarDragStartWidth /
    //   detailDragStartWidth 5 个 read-only proxy — caller 全部直读 model.X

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

    var body: some View {
        bodyContent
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
//   跟 BatchRenameSheet.swift:161 同范式
// access-scan: ignore force_unwrap V6.297.2 Preview 范式 — #Preview 宏内 try! ModelContainer idiomatic, 失败 Preview 不渲染 (vs app 崩), dev-only 副作用
#Preview {
    let previewContainer = try! ModelContainer(for: Schema(versionedSchema: ImageGallerySchemaV2.self), configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
    ContentView(settings: UserSettings(), modelContext: previewContainer.mainContext)
        .frame(width: 1000, height: 700)
}
