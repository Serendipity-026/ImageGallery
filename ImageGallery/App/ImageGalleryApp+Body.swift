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
//    - modelContainer (主 file) — primary Window root .modelContainer(...)
//    - init() ModelContainer 启动 (主 file)
//    - AppDelegate.handleOpenURL (AppDelegate+URLScheme.swift)
//    - Settings scene sizing and main window command routing
//

import Combine
import Foundation
import SwiftUI
import SwiftData
import AppKit

extension ImageGalleryApp {
    private func dismissWebPageConfirmation() {
        guard pendingWebPage != nil else { return }
        pendingWebPage = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard pendingWebPage == nil, !webPageImportInProgress, !queuedWebPages.isEmpty else { return }
            pendingWebPage = queuedWebPages.removeFirst()
        }
    }

    private func scheduleNextWebConfirmation() {
        Task { @MainActor in
            // Allow the current native alert to dismiss before presenting another.
            try? await Task.sleep(for: .milliseconds(250))
            webImportQueue.confirmationDismissed()
        }
    }

    @SceneBuilder var bodyContent: some Scene {
        // The library owns shared navigation/model state, so expose one native
        // singleton Window. openWindow(id:) displays or focuses this same scene.
        Window(Term.library, id: MainWindowScenePolicy.sceneID) {
            // init 中直接传 ModelContext，避免依赖 .task 后续注入。
            ContentView(settings: sharedSettings, modelContext: modelContainer.mainContext)
                // imagegallery:// URL scheme: 解析 URL 后存 pending photo ID，ContentView onAppear 消费。
                .onOpenURL { url in
                    AppDelegate.handleOpenURL(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: .pendingWebImageImport)) { notification in
                    guard let batch = notification.object as? WebImageImportBatch else { return }
                    webImportQueue.enqueue(batch)
                }
                .onReceive(NotificationCenter.default.publisher(for: .pendingWebPageImport)) { notification in
                    guard let request = notification.object as? WebPageImportRequest else { return }
                    if pendingWebPage == nil && queuedWebPages.isEmpty && !webPageImportInProgress { pendingWebPage = request }
                    else { queuedWebPages.append(request) }
                }
                .alert("保存网页", isPresented: Binding(get: { pendingWebPage != nil }, set: { if !$0 { dismissWebPageConfirmation() } })) {
                    Button("保存") {
                        webPageImportInProgress = true
                        if let request = pendingWebPage { ExternalCommandBridge.post(.importWebPage(request)) }
                        dismissWebPageConfirmation()
                    }
                    Button(Copy.cancel, role: .cancel) { dismissWebPageConfirmation() }
                } message: {
                    if let request = pendingWebPage {
                        Text("保存“\(request.title.isEmpty ? (request.pageURL.host ?? "网页") : request.title)”及网页链接。确认后将尝试下载公开封面。")
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .webImageImportFinished)) { _ in
                    webImportQueue.importFinished()
                    webPageImportInProgress = false
                    if pendingWebPage == nil, !queuedWebPages.isEmpty {
                        pendingWebPage = queuedWebPages.removeFirst()
                    }
                }
                .sheet(isPresented: $showShortcutsSheet) {
                    KeyboardShortcutsSheet()
                }
                .alert(
                    Copy.settingsBackupTitle,
                    isPresented: Binding(
                        get: { startupRestoreReport != nil },
                        set: { if !$0 { startupRestoreReport = nil } }
                    )
                ) {
                    Button(Copy.ok) { startupRestoreReport = nil }
                } message: {
                    if let report = startupRestoreReport {
                        Text(
                            report.restored
                                ? (report.preferencesRestored
                                    ? Copy.settingsRestoreComplete
                                    : Copy.settingsRestoreLibraryOnly)
                                : report.message
                        )
                    }
                }
                .alert(
                    Copy.webImportConfirmTitle,
                    isPresented: Binding(
                        get: { webImportQueue.current != nil },
                        set: { if !$0, webImportQueue.current != nil { webImportQueue.cancel(); scheduleNextWebConfirmation() } }
                    )
                ) {
                    Button(Copy.webImportConfirmAction) {
                        guard let batch = webImportQueue.confirm() else { return }
                        scheduleNextWebConfirmation()
                        ExternalCommandBridge.post(.importWebImages(batch.requests))
                    }
                    Button(Copy.cancel, role: .cancel) {
                        webImportQueue.cancel()
                        scheduleNextWebConfirmation()
                    }
                } message: {
                    if let batch = webImportQueue.current {
                        if batch.requests.count == 1 {
                            Text(String(format: Copy.webImportConfirmMessage, batch.sourceHost))
                        } else if batch.hasMultipleSourceHosts {
                            Text(String.localizedStringWithFormat(
                                String(localized: "webImportMultipleSourcesConfirm", defaultValue: "%lld 张来自不同网站的图片请求保存到图库。确认后才会开始下载。"),
                                batch.requests.count
                            ))
                        } else {
                            Text(String(
                                format: Copy.webImportBatchConfirmMessage,
                                String(batch.requests.count),
                                batch.sourceHost
                            ))
                        }
                        if !webImportQueue.waiting.isEmpty {
                            Text(String.localizedStringWithFormat(
                                String(localized: "webImportQueuedBatches", defaultValue: "另有 %lld 批图片等待处理。"),
                                webImportQueue.waiting.count
                            ))
                        }
                    }
                }
                .appPresentationEnvironment(settings: sharedSettings, launchLanguage: launchLanguage)
                // 启动时 resolve 一次 bookmark，缓存 path 给 SettingsView 显示。
                .task {
                    sharedSettings.resolveImportLocationBookmarkIfNeeded()
                }
                .registersMainWindowReopenAction()
        }
        // Default 1280×800. The split-view detail declares the usable content
        // floor; SwiftUI combines it with the optional sidebar and toolbar to
        // derive the native NSWindow minimum size for each visibility state.
        .defaultSize(width: 1280, height: 800)
        .defaultLaunchBehavior(.presented)
        .windowResizability(.contentMinSize)
        // Explicitly retain native restoration for the primary window. macOS
        // remembers the last valid size, position, and display according to the
        // user's system restoration preference; the default size remains the
        // fallback for a first launch or an unavailable display.
        .restorationBehavior(.automatic)
        // Keep scene-level SwiftUI toolbar styling disabled. When the toolbar
        // returns, it should be owned by an AppKit window controller.
        .modelContainer(modelContainer)
        // macOS 标准 Settings scene，使用与主窗口和菜单相同的 sharedSettings 实例。
        Settings {
            SettingsView(settings: sharedSettings, modelContainer: modelContainer)
                .appPresentationEnvironment(settings: sharedSettings, launchLanguage: launchLanguage)
                .registersSettingsWindowIdentity()
        }
        // Settings is a transient utility scene: it has its own identity and
        // sizing, never launches or restores as the primary navigation window.
        .defaultSize(
            width: SettingsLayoutMetrics.contentWidth,
            height: SettingsLayoutMetrics.contentHeight
        )
        .restorationBehavior(.disabled)
        .windowResizability(.contentMinSize)
        // Settings is a two-column surface, not a document window: hide the
        // title bar so only the sidebar and the content pane define the
        // window chrome.
        .windowStyle(.hiddenTitleBar)
        .commands {
            MainWindowReopenCommands()
            // Let SwiftUI/AppKit own the standard View > Show/Hide Sidebar
            // command and its system shortcut (Control-Command-S).
            SidebarCommands()
            // File 菜单：Open Recent（macOS 标准子菜单）
            //   显示最近 20 个导入的照片 URL
            //   点击 → NSWorkspace.activateFileViewerSelecting 在 Finder 中揭示
            CommandGroup(after: .newItem) {
                // File > Import... routes through focused main-window actions.
                FocusedMainWindowCommandButton(title: Copy.importAction + "…") { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command])
                FocusedMainWindowCommandButton(title: Copy.menuImportFolder) { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                // 标准的 "File > Open Recent" 位置
                Menu(Copy.openRecent) {
                    RecentPhotosMenu()
                }
                // New folder uses the same focused action route as the main window shortcut.
                FocusedMainWindowCommandButton(title: Copy.menuNewAlbum + "…") { $0.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                FocusedMainWindowCommandButton(title: Copy.newTag + "…") { $0.newTag() }
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.batchRenameTitle + "…",
                    isEnabled: { $0.canBatchRename }
                ) { $0.batchRename() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                FocusedMainWindowCommandButton(
                    title: Copy.menuExport,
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
                // Copy and Select All remain system responder-chain commands.
                // Photo surfaces participate with onCommand; text editors keep
                // their native editing behavior and first-responder priority.
                // Deselect stays discoverable in this menu but has no ⌘ key:
                // Esc is handled by gridInputHandling, and ⌘D is reserved for
                // the macOS "Duplicate" convention in Finder-like contexts.
                FocusedMainWindowCommandButton(
                    title: Copy.menuDeselectAll,
                    isEnabled: { $0.canDeselectAll }
                ) { $0.deselectAll() }
                FocusedMainWindowCommandButton(
                    title: Copy.menuSearch,
                    isEnabled: { $0.canFocusSearch }
                ) { $0.focusSearch() }
                .keyboardShortcut("f", modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.menuStartSpeaking,
                    isEnabled: { $0.canSpeakSelection }
                ) { $0.speakSelection() }
                // Command-M belongs to Window > Minimize on macOS. Keep
                // Markup discoverable in the menu without stealing it.
                FocusedMainWindowCommandButton(
                    title: Copy.markupMenu,
                    isEnabled: { $0.canMarkup }
                ) { $0.markup() }
            }
            // Keep app-specific view commands after the native sidebar group.
            CommandGroup(after: .sidebar) {
                // 单图详情列由 ImmersivePhotoView 内置；这里保留 inspector command route。
                FocusedMainWindowCommandButton(
                    title: Copy.menuToggleInspector,
                    isEnabled: { $0.canToggleInspector }
                ) { $0.toggleInspector() }
                .keyboardShortcut("i", modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverZoomIn,
                    isEnabled: { $0.canZoomIn }
                ) { $0.zoomIn() }
                .keyboardShortcut(ZoomShortcuts.zoomIn.key, modifiers: ZoomShortcuts.zoomIn.modifiers)
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverZoomOut,
                    isEnabled: { $0.canZoomOut }
                ) { $0.zoomOut() }
                .keyboardShortcut(ZoomShortcuts.zoomOut.key, modifiers: ZoomShortcuts.zoomOut.modifiers)
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverFit,
                    isEnabled: { $0.canResetZoom }
                ) { $0.resetZoom() }
                FocusedMainWindowCommandButton(
                    title: Copy.zoomPopoverActualSize,
                    isEnabled: { $0.canActualSize }
                ) { $0.actualSize() }
                FocusedMainWindowCommandButton(title: Copy.shortcutsResetFilter) { $0.resetFilters() }
                .keyboardShortcut("r", modifiers: [.command])
                // ⌘[ / ⌘] 上一张/下一张。
                NavigateMenuItems()
                Divider()
                // 视图切换使用 ⌥1/⌥2，避开侧边栏 section 的 ⌘1-6。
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
                FocusedMainWindowCommandButton(title: Copy.menuToggleSortDirection) { $0.toggleSortDirection() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                Divider()
                // ⌘0 already clears the rating (RatingShortcuts). ⌘Delete is
                // left to the system .onDeleteCommand so it means "delete" as
                // it does in Finder/Mail; never bind it to a non-destructive edit.
                FocusedMainWindowCommandButton(
                    title: Copy.clearRating,
                    isEnabled: { $0.canClearRating }
                ) { $0.clearRating() }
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
            CommandMenu(Copy.menuImage) {
                RatingMenuItems()
                AddToAlbumMenuItems()
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.revealInFinder,
                    isEnabled: { $0.canRevealInFinder }
                ) { $0.revealInFinder() }
                FocusedMainWindowCommandButton(
                    title: Copy.toolbarMoveToRecycleBin,
                    isEnabled: { $0.canDelete }
                ) { $0.deletePhotos() }
            }
}
    }
}
