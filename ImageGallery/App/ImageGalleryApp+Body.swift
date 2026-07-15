//
//  ImageGalleryApp+Body.swift
//  ImageGallery
//
//  ImageGalleryApp scene composition.
//
//  关联字段:
//    - @NSApplicationDelegateAdaptor (主 file) — AppDelegate 注入
//    - @State sharedSettings / showShortcutsSheet (主 file property wrapper) — body 调
//    - sharedSettings.X 多个 @Observable 属性 (主 file) — body .commands menu 改
//    - modelContainer (主 file) — WindowGroup root .modelContainer(...)
//    - init() ModelContainer 启动 (主 file)
//    - AppDelegate.handleOpenURL (AppDelegate+URLScheme.swift)
//    - Settings scene sizing and main window command routing
//

import Foundation
import SwiftUI
import SwiftData
import AppKit

extension ImageGalleryApp {
    @SceneBuilder var bodyContent: some Scene {
        // WindowGroup id 让 macOS 稳定追踪窗口；defaultSize 给首次启动一个合理尺寸。
        WindowGroup(Term.library, id: "main") {
            // init 中直接传 ModelContext，避免依赖 .task 后续注入。
            ContentView(settings: sharedSettings, modelContext: modelContainer.mainContext)
                // imagegallery:// URL scheme: 解析 URL 后存 pending photo ID，ContentView onAppear 消费。
                .onOpenURL { url in
                    AppDelegate.handleOpenURL(url)
                }
                .sheet(isPresented: $showShortcutsSheet) {
                    KeyboardShortcutsSheet()
                }
                // sharedSettings.language 已是 BCP 47 locale id，直接注入 SwiftUI locale。
                .environment(\.locale, Locale(identifier: sharedSettings.language))
                // 启动时 resolve 一次 bookmark，缓存 path 给 SettingsView 显示。
                .task {
                    sharedSettings.resolveImportLocationBookmarkIfNeeded()
                }
        }
        // 默认 1280×800；contentMinSize 由 layout 决定。
        //   侧栏 160pt + 工具栏 200pt + grid 400pt + 详情 320pt = 1080pt 横向最小
        //   纵向 toolbar 30 + 状态栏 24 + grid 200 = 254pt 最小
        //   13" MacBook (1280×800) 能完整用；更小屏幕 contentMinSize 会兜底
        .defaultSize(width: 1280, height: 800)
        .windowResizability(.contentMinSize)
        // 关 macOS / SwiftUI window state restoration。
        // AppKit 恢复旧 NSToolbarItem 后，SwiftUI ToolbarBridge 再插入同 identifier item 会触发 assertion。
        // 当前主窗口禁用 restoration，并把 search 移出 toolbar，降低启动恢复路径风险。
        //   范围: 主 WindowGroup — Settings scene 不需要 restoration (用户 ⌘, 重新弹, 不该还原历史 size)
        .restorationBehavior(.disabled)
        // Keep scene-level SwiftUI toolbar styling disabled. When the toolbar
        // returns, it should be owned by an AppKit window controller.
        .modelContainer(modelContainer)
        // macOS 标准 Settings scene，使用与主窗口和菜单相同的 sharedSettings 实例。
        Settings {
            SettingsView(settings: sharedSettings)
        }
        // Settings scene 独立窗口尺寸。
        .defaultSize(width: 640, height: 520)
        .windowResizability(.contentMinSize)
        .commands {
            // File 菜单：Open Recent（macOS 标准子菜单）
            //   显示最近 20 个导入的照片 URL
            //   点击 → NSWorkspace.activateFileViewerSelecting 在 Finder 中揭示
            CommandGroup(after: .newItem) {
                // File > Import... routes through focused main-window actions.
                // access-scan: ignore async_call_without_await scanner false positive: $0.importPhotos() 调 MainWindowFocusedActions.importPhotos 字段 = () -> Void sync; 与 ImportViewModel.importPhotos(urls:) async 重名, scanner regex 误判
                FocusedMainWindowCommandButton(title: Copy.importAction + "…") { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command])
                FocusedMainWindowCommandButton(title: "导入文件夹…") { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                // 标准的 "File > Open Recent" 位置
                Menu(Copy.openRecent) {
                    RecentPhotosMenu()
                }
                // New folder uses the same focused action route as the main window shortcut.
                FocusedMainWindowCommandButton(title: Copy.menuNewAlbum + "…") { $0.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.batchRenameTitle + "…",
                    isEnabled: { $0.canBatchRename }
                ) { $0.batchRename() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                FocusedMainWindowCommandButton(
                    title: "导出…",
                    isEnabled: { $0.canExport }
                ) { $0.exportPhotos() }
                .keyboardShortcut("e", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.menuShare,
                    isEnabled: { $0.canShare }
                ) { $0.share() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.menuEmptyTrash,
                    isEnabled: { $0.canEmptyTrash }
                ) { $0.emptyTrash() }
                .help(Copy.menuEmptyTrashTooltip)
            }
            // Speech command 放在 Edit 菜单的 pasteboard 段后。
            CommandGroup(after: .pasteboard) {
                Divider()
                // Selection commands are routed through focused main-window actions.
                FocusedMainWindowCommandButton(
                    title: Copy.menuSelectAll,
                    isEnabled: { $0.canSelectAll }
                ) { $0.selectAll() }
                .keyboardShortcut("a", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.menuDeselectAll,
                    isEnabled: { $0.canDeselectAll }
                ) { $0.deselectAll() }
                .keyboardShortcut("d", modifiers: [.command])
                FocusedMainWindowCommandButton(title: Copy.menuSearch) { $0.focusSearch() }
                .keyboardShortcut("f", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: "移到回收站",
                    isEnabled: { $0.canDelete }
                ) { $0.deletePhotos() }
                .keyboardShortcut(.delete, modifiers: [])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.menuStartSpeaking,
                    isEnabled: { $0.canSpeakSelection }
                ) { $0.speakSelection() }
                // Markup command 放在 Edit menu，使用 Photos 风格的 ⌘M。
                FocusedMainWindowCommandButton(
                    title: Copy.markupMenu,
                    isEnabled: { $0.canMarkup }
                ) { $0.markup() }
                .keyboardShortcut("m", modifiers: [.command])
            }
            // Keep this empty replacement as a workaround for a SwiftUI
            // Commands scene-construction crash observed under the XCUITest
            // host on macOS 26. Restore Services only after that platform
            // regression has a reproducible workaround.
            CommandGroup(replacing: .systemServices) {
                EmptyView()
            }
            // macOS 原生 View 菜单（在 View 菜单里加 Toggle 项）
            CommandGroup(after: .sidebar) {
                Toggle(Copy.showSidebar, isOn: $sharedSettings.showSidebar)
                    // ⌘\ 避开 ⌘⇧S 排序快捷键。
                    .keyboardShortcut("\\", modifiers: [.command])
                    // ⌘B 兼容 Finder 用户的侧栏切换肌肉记忆。
                    .keyboardShortcut("b", modifiers: [.command])
                // 单图详情列由 ImmersivePhotoView 内置；这里保留 inspector command route。
                FocusedMainWindowCommandButton(
                    title: Copy.menuToggleInspector,
                    isEnabled: { $0.canToggleInspector }
                ) { $0.toggleInspector() }
                .keyboardShortcut("i", modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverZoomIn,
                    isEnabled: { $0.canZoom }
                ) { $0.zoomIn() }
                .keyboardShortcut("+", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverZoomOut,
                    isEnabled: { $0.canZoom }
                ) { $0.zoomOut() }
                .keyboardShortcut("-", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverFit,
                    isEnabled: { $0.canZoom }
                ) { $0.resetZoom() }
                .keyboardShortcut("0", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverActualSize,
                    isEnabled: { $0.canActualSize }
                ) { $0.actualSize() }
                // ⌘[ / ⌘] 上一张/下一张。
                NavigateMenuItems()
                Divider()
                // 视图切换使用 ⌥1/⌥2/⌥3，避开侧边栏 section 的 ⌘1-6。
                Button {
                    sharedSettings.viewModeRaw = ViewMode.grid.rawValue
                } label: {
                    Text(Copy.viewModeGridFull)
                }
                .keyboardShortcut("1", modifiers: .option)
                Button {
                    sharedSettings.viewModeRaw = ViewMode.list.rawValue
                } label: {
                    Text(Copy.viewModeListFull)
                }
                .keyboardShortcut("2", modifiers: .option)
                Button {
                    sharedSettings.viewModeRaw = ViewMode.timeline.rawValue
                } label: {
                    Text(Copy.viewModeTimelineFull)
                }
                .keyboardShortcut("3", modifiers: .option)
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.contextMenuRotateLeft,
                    isEnabled: { $0.canRotate }
                ) { $0.rotateLeft() }
                .keyboardShortcut(.leftArrow, modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.contextMenuRotateRight,
                    isEnabled: { $0.canRotate }
                ) { $0.rotateRight() }
                .keyboardShortcut(.rightArrow, modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(title: "切换排序方向") { $0.toggleSortDirection() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.clearRating,
                    isEnabled: { $0.canClearRating }
                ) { $0.clearRating() }
                .keyboardShortcut(.delete, modifiers: [.command])
            }
            // Settings scene 自动提供 app menu 的 Settings 项；这里只替换 Undo/Redo 菜单段。
            CommandGroup(replacing: .undoRedo) {
                UndoRedoMenuButtons()
            }
            // Help 菜单提供快捷键速查和 crash log 定位。
            CommandGroup(replacing: .help) {
                Button(Copy.keyboardShortcutsMenu) {
                    showShortcutsSheet = true
                }
                Divider()
                Button(Copy.helpRevealCrashLogs) {
                    CrashReporter.revealLogsInFinder()
                }
            }
            CommandMenu("Image") {
                FocusedMainWindowCommandButton(
                    title: Copy.toolbarFavoriteLabel,
                    isEnabled: { $0.canFavorite }
                ) { $0.favoritePhotos() }
                .keyboardShortcut("f", modifiers: [])
                FocusedMainWindowCommandButton(
                    title: Copy.clearRating,
                    isEnabled: { $0.canClearRating }
                ) { $0.clearRating() }
                AddToAlbumMenuItems()
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.revealInFinder,
                    isEnabled: { $0.canRevealInFinder }
                ) { $0.revealInFinder() }
                FocusedMainWindowCommandButton(
                    title: "移到回收站",
                    isEnabled: { $0.canDelete }
                ) { $0.deletePhotos() }
            }
}
    }
}
