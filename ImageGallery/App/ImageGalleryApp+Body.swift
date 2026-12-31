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
    private func webImageConfirmationMessage(_ batch: WebImageImportBatch) -> String {
        let message: String
        if batch.requests.count == 1 {
            message = String(format: Copy.Import.webImportConfirmMessage, batch.sourceHost)
        } else if batch.hasMultipleSourceHosts {
            message = String.localizedStringWithFormat(
                String(localized: "webImportMultipleSourcesConfirm", defaultValue: "%lld 张来自不同网站的图片请求保存到图库。确认后才会开始下载。"),
                batch.requests.count
            )
        } else {
            message = String(format: Copy.Import.webImportBatchConfirmMessage, Int64(batch.requests.count), batch.sourceHost)
        }
        guard webImportQueue.waitingImageCount > 0 else { return message }
        let queued = String.localizedStringWithFormat(
            String(localized: "webImportQueuedBatches", defaultValue: "另有 %lld 批图片等待处理。"),
            webImportQueue.waitingImageCount
        )
        return "\(message)\n\n\(queued)"
    }

    @SceneBuilder var bodyContent: some Scene {
        // The library owns shared navigation/model state, so expose one native
        // singleton Window. openWindow(id:) displays or focuses this same scene.
        Window(Term.library, id: MainWindowScenePolicy.sceneID) {
            // init 中直接传 ModelContext，避免依赖 .task 后续注入。
            ContentView(settings: sharedSettings, modelContext: modelContainer.mainContext)
                #if DEBUG
                .environment(\.simulateReducedTransparency, AppRuntimeEnvironment.uiTestReduceTransparencyOverride() == true)
                #endif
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
                    webImportQueue.enqueue(request)
                }
                .onReceive(NotificationCenter.default.publisher(for: .webImageImportFinished)) { notification in
                    guard let id = notification.object as? UUID else { return }
                    webImportQueue.importFinished(id: id)
                }
                .sheet(isPresented: $showShortcutsSheet) {
                    KeyboardShortcutsSheet()
                }
                #if DEBUG
                .sheet(isPresented: $showDialogLayoutTestFixture) {
                    if ProcessInfo.processInfo.arguments.contains("-uitest-form-dialog-layout") {
                        AppFormDialog(title: "A deliberately long form title that needs to wrap across several lines",
                                      message: "The footer should remain available while the form scrolls.", width: 320, height: 360) {
                            ForEach(0..<20) { index in
                                Text("Form row \(index)")
                            }
                        } actions: {
                            Button("Cancel and return to the previous screen") { showDialogLayoutTestFixture = false }
                                .sheetSecondaryActionStyle()
                                .keyboardShortcut(.cancelAction)
                                .accessibilityIdentifier("layoutFixtureCancel")
                            Button("Continue with the selected operation") { showDialogLayoutTestFixture = false }
                                .sheetPrimaryActionStyle()
                                .accessibilityIdentifier("layoutFixtureContinue")
                        }
                    } else {
                        AppDialog(title: "A deliberately long dialog title that needs to wrap across several lines",
                                  message: (1...24).map { "第 \($0) 项 · 请检查项目名称和素材保存位置。" }.joined(separator: "\n"), width: 320) {
                            EmptyView()
                        } actions: {
                            Button("Cancel and return to the previous screen") { showDialogLayoutTestFixture = false }
                                .sheetSecondaryActionStyle()
                                .keyboardShortcut(.cancelAction)
                                .accessibilityIdentifier("layoutFixtureCancel")
                            Button("Continue with the selected operation") { showDialogLayoutTestFixture = false }
                                .sheetPrimaryActionStyle()
                                .accessibilityIdentifier("layoutFixtureContinue")
                        }
                    }
                }
                #endif
                .sheet(isPresented: Binding(
                        get: { startupRestoreReport != nil },
                        set: { if !$0 { startupRestoreReport = nil } }
                    )) {
                    if let report = startupRestoreReport {
                        AppInformationDialog(
                            title: Copy.Settings.settingsBackupTitle,
                            message: report.restored
                                ? (report.preferencesRestored
                                    ? Copy.Settings.settingsRestoreComplete
                                    : Copy.Settings.settingsRestoreLibraryOnly)
                                : report.message
                        )
                    }
                }
                .sheet(isPresented: Binding(
                        get: { webImportQueue.current != nil },
                        set: { if !$0 { webImportQueue.cancel() } }
                    ), onDismiss: { webImportQueue.confirmationDismissed() }) {
                    switch webImportQueue.current {
                    case .page(let request):
                        AppConfirmationDialog(
                            title: Copy.Import.webPageConfirmTitle,
                            message: String.localizedStringWithFormat(
                                Copy.Import.webPageConfirmMessage,
                                request.title.isEmpty ? (request.pageURL.host ?? Copy.Import.webPageFallbackTitle) : request.title
                            ),
                            actionTitle: Copy.Library.albumSheetSave,
                            actionIdentifier: "confirmWebPageImport"
                        ) {
                            guard let id = webImportQueue.confirm() else { return }
                            ExternalCommandBridge.post(.importWebPage(request, id: id))
                        }
                    case .images(let batch):
                        AppConfirmationDialog(
                            title: Copy.Import.webImportConfirmTitle,
                            message: webImageConfirmationMessage(batch),
                            actionTitle: Copy.Import.webImportConfirmAction,
                            actionIdentifier: "confirmWebImageImport"
                        ) {
                            guard let id = webImportQueue.confirm() else { return }
                            ExternalCommandBridge.post(.importWebImages(batch.requests, id: id))
                        }
                    case nil:
                        EmptyView()
                    }
                }
                .appPresentationEnvironment(settings: sharedSettings, launchLanguage: launchLanguage)
                // 启动时 resolve 一次 bookmark，缓存 path 给 SettingsView 显示。
                .task {
                    sharedSettings.resolveImportLocationBookmarkIfNeeded()
                    #if DEBUG
                    installDialogTestFixtures()
                    #endif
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
                FocusedMainWindowCommandButton(title: Copy.Feedback.importAction + "…") { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command])
                FocusedMainWindowCommandButton(title: Copy.Navigation.menuImportFolder) { $0.importPhotos() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                // 标准的 "File > Open Recent" 位置
                Menu(Copy.Navigation.openRecent) {
                    RecentPhotosMenu()
                }
                // New folder uses the same focused action route as the main window shortcut.
                FocusedMainWindowCommandButton(title: Copy.Navigation.menuNewAlbum + "…") { $0.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                FocusedMainWindowCommandButton(title: Copy.Navigation.newTag + "…") { $0.newTag() }
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.batchRenameTitle + "…",
                    isEnabled: { $0.canBatchRename }
                ) { $0.batchRename() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.menuExport,
                    isEnabled: { $0.canExport }
                ) { $0.exportPhotos() }
                .keyboardShortcut("e", modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.Import.menuShare,
                    isEnabled: { $0.canShare }
                ) { $0.share() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Import.menuEmptyTrash,
                    isEnabled: { $0.canEmptyTrash }
                ) { $0.emptyTrash() }
                .help(Copy.Import.menuEmptyTrashTooltip)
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
                    title: Copy.Import.menuDeselectAll,
                    isEnabled: { $0.canDeselectAll }
                ) { $0.deselectAll() }
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.menuSearch,
                    isEnabled: { $0.canFocusSearch }
                ) { $0.focusSearch() }
                .keyboardShortcut("f", modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Import.menuStartSpeaking,
                    isEnabled: { $0.canSpeakSelection }
                ) { $0.speakSelection() }
                // Command-M belongs to Window > Minimize on macOS. Keep
                // Markup discoverable in the menu without stealing it.
                FocusedMainWindowCommandButton(
                    title: Copy.Feedback.markupMenu,
                    isEnabled: { $0.canMarkup }
                ) { $0.markup() }
            }
            // Keep app-specific view commands after the native sidebar group.
            CommandGroup(after: .sidebar) {
                // 单图详情列由 ImmersivePhotoView 内置；这里保留 inspector command route。
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.menuToggleInspector,
                    isEnabled: { $0.canToggleInspector }
                ) { $0.toggleInspector() }
                .keyboardShortcut("i", modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Accessibility.zoomPopoverZoomIn,
                    isEnabled: { $0.canZoomIn }
                ) { $0.zoomIn() }
                .keyboardShortcut(ZoomShortcuts.zoomIn.key, modifiers: ZoomShortcuts.zoomIn.modifiers)
                FocusedMainWindowCommandButton(
                    title: Copy.Accessibility.zoomPopoverZoomOut,
                    isEnabled: { $0.canZoomOut }
                ) { $0.zoomOut() }
                .keyboardShortcut(ZoomShortcuts.zoomOut.key, modifiers: ZoomShortcuts.zoomOut.modifiers)
                FocusedMainWindowCommandButton(
                    title: Copy.Accessibility.zoomPopoverFit,
                    isEnabled: { $0.canResetZoom }
                ) { $0.resetZoom() }
                .keyboardShortcut(ZoomShortcuts.fit.key, modifiers: ZoomShortcuts.fit.modifiers)
                FocusedMainWindowCommandButton(
                    title: Copy.Accessibility.zoomPopoverActualSize,
                    isEnabled: { $0.canActualSize }
                ) { $0.actualSize() }
                FocusedMainWindowCommandButton(title: Copy.Settings.shortcutsResetFilter) { $0.resetFilters() }
                .keyboardShortcut("r", modifiers: [.command])
                // ⌘[ / ⌘] 上一张/下一张。
                NavigateMenuItems()
                Divider()
                // 视图切换使用 ⌥1/⌥2，避开侧边栏 section 的 ⌘1-6。
                Button {
                    sharedSettings.viewModeRaw = ViewMode.grid.rawValue
                } label: {
                    Text(Copy.Navigation.viewModeGridFull)
                }
                .keyboardShortcut("1", modifiers: .option)
                Button {
                    sharedSettings.viewModeRaw = ViewMode.list.rawValue
                } label: {
                    Text(Copy.Navigation.viewModeListFull)
                }
                .keyboardShortcut("2", modifiers: .option)
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.contextMenuRotateLeft,
                    isEnabled: { $0.canRotate }
                ) { $0.rotateLeft() }
                .keyboardShortcut(.leftArrow, modifiers: [.command])
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.contextMenuRotateRight,
                    isEnabled: { $0.canRotate }
                ) { $0.rotateRight() }
                .keyboardShortcut(.rightArrow, modifiers: [.command])
                Divider()
                FocusedMainWindowCommandButton(title: Copy.Navigation.menuToggleSortDirection) { $0.toggleSortDirection() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            // Help 菜单提供快捷键速查和 crash log 定位。
            CommandGroup(replacing: .help) {
                Button(Copy.Feedback.keyboardShortcutsMenu) {
                    showShortcutsSheet = true
                }
                Divider()
                Button(Copy.Settings.helpRevealCrashLogs) {
                    CrashReporter.revealLogsInFinder()
                }
            }
            CommandMenu(Copy.Navigation.menuImage) {
                RatingMenuItems()
                AddToAlbumMenuItems()
                Divider()
                FocusedMainWindowCommandButton(
                    title: Copy.Navigation.revealInFinder,
                    isEnabled: { $0.canRevealInFinder }
                ) { $0.revealInFinder() }
                FocusedMainWindowCommandButton(
                    title: Copy.Accessibility.toolbarMoveToRecycleBin,
                    isEnabled: { $0.canDelete }
                ) { $0.deletePhotos() }
            }
}
    }
}
