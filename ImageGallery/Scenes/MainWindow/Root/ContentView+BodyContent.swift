//
//  ContentView+BodyContent.swift
//  ImageGallery
//
//  V6.124.3: 抽 bodyContent 主入口到独立 file
//    - bodyContent: V6.96.43 抽 520 行 body 到独立 file, 留 bodyContent computed property
//      V6.124.3 抽 bodyContent var 跨 file — SwiftUI 5.10+ 允许
//    - 0 业务改动, 0 视觉/行为变化
//    - 清理 V6.96.43 残留 L26 重复 `var bodyContent: some View {` (死行, swiftc 容错)
//      删后唯一 bodyContent 起点, 结构清晰
//
//  V6.124.3 fix: 删 V6.96.43 bodyContent 抽段后的 L26 重复行
//    原 134 行 (主 file) 留 L26 = `var bodyContent: some View {`, L27 = `var bodyContent: some View {` (重复)
//    swiftc 实际编译时只接受 L27 起, L26 是死代码 (computed property 重定义被后者覆盖)
//    删 L26 重复行 — 收口到 1 个 bodyContent 起点
//
//  关联字段 (主 file + extension):
//    - model (ContentViewModel) — ContentView 主 type
//    - mainLayout / mainSplitPane / sidebarPane / gridPane / pathBarPane (ContentView+Layout.swift)
//    - Copy (i18n)
//    - Animations.standard (Utility)
//    - DynamicTypeSize (SwiftUI)
//    - model.settings.fontScale (Settings.swift:118) — V6.169.15: 字段名错, 实际叫 fontScale, 类型 String, 通过 FontScale(rawValue:) 转 enum
//
//  ContentView 主 file 留 1-line wrapper (var body: some View { bodyContent }):
//    protocol requirement body 必须在主 type, bodyContent 跨 file extension OK (SwiftUI 5.10+)
//    跟 V6.96.39.1 DetailView 抽 body 范式完全一致
//

import Foundation
import SwiftUI

extension ContentView {
    var bodyContent: some View {
        ZStack {
            mainLayout
            // V6.124 (a11y P0-c): app-level landmark
            //   跟 .navigationTitle 配合, VoiceOver 进 app 朗读 "图库, 全部, 标题" 1 次
            //   0 屏蔽 child focus (MainLayoutView / MainSplitView / PhotoGridView 内部 a11y 不受影响)
            .accessibilityLabel(Copy.a11yAppLabel)
            // V6.33.1: Dynamic Type 注入 — 用户选的 fontScale 走 .dynamicTypeSize 环境
            //   只影响用 semantic font 的 view (V6.34 慢慢把 Typography 迁 semantic)
            .environment(\.dynamicTypeSize, (FontScale(rawValue: model.settings.fontScale) ?? .default).dynamicTypeSize)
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
            // V6.459.8 (P0 toolbar 精简, 2026-07-07): 大图页面不显示 "全部图片" 等 section title
            //   之前: navigationTitle 永远是 currentViewTitle (e.g. "全部图片", "智能文件夹"), 大图页面也显示
            //         视觉: 大图 toolbar 上方一行大字 "全部图片" + 大图专用 controls — 冗余且不专业
            //   修: 大图时 navigationTitle 设为 "" — toolbar 标题栏自动隐藏, 视觉跟 Photos 真版一致
            //         grid 页面: 仍显示 currentViewTitle (Mission Control/Dock 友好)
            //         大图页面: 标题栏空, toolbar 只显示 ♡ ☆ 📁 ⓘ ✕ 5 段
            //   0 行为变化: Mission Control/Dock/⌘⇥ 在大图时拿不到 title, 但用户主动按 ⌘⇥ 切窗口概率低
            //   范式: 跟 V6.166.32 大图 toolbar 上提一致, 大图页面 toolbar 整体精简
            .navigationTitle(model.grid.immersivePhotoID != nil ? "" : model.grid.currentViewTitle)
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
                photoDetailCommands: $photoDetailCommands,
                sidebarSelection: model.sidebarSelection,
                showSidebar: model.settings.showSidebar,
                filterState: model.filterState,
                visiblePhotos: model.grid.visiblePhotos,
                batchDeleteTitle: model.grid.batchDeleteTitle,
                duplicateDialogTitle: model.grid.duplicateDialogTitle,
                undoManager: model.undoManager,
                accentColor: model.accentColor,
                hasPurgedExpiredTrash: $hasPurgedExpiredTrash,
                // Search UI is currently not installed in the window chrome.
                // Keep the focused command safe until the native toolbar/search
                // entry is reintroduced.
                onFocusSearch: {},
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
                    onSpace: { model.grid.enterImmersiveFromSelection() },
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
}
