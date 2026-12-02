//
//  ImageGalleryApp.swift
//  ImageGallery
//
//  应用入口。注册 SwiftData 容器、设置 AppDelegate、加 View 菜单。
//

import SwiftUI
import AppKit
import SwiftData


// AppDelegate handles app lifecycle, URL scheme routing, and process-level
// observers. SwiftUI/AppKit own native window restoration and delegation.
final class AppDelegate: NSObject, NSApplicationDelegate {
    // Retained so applicationWillTerminate can unregister it.
    var accessibilityObserverToken: NSObjectProtocol?
    private var reopenMainWindow: (() -> Void)?

    func registerMainWindowReopenAction(_ action: @escaping () -> Void) {
        reopenMainWindow = action
    }

    @discardableResult
    func reopenMainWindowIfNeeded(hasVisibleWindows _: Bool) -> Bool {
        // AppKit's flag includes Settings and auxiliary windows. The Dock
        // contract is specifically about the primary library window.
        let hasVisibleMainWindow = NSApp.windows.contains {
            $0.identifier == MainWindowScenePolicy.windowIdentifier && $0.isVisible
        }
        return requestMainWindowReopen(hasVisibleMainWindow: hasVisibleMainWindow)
    }

    @discardableResult
    func requestMainWindowReopen(hasVisibleMainWindow: Bool) -> Bool {
        guard !hasVisibleMainWindow else { return true }
        if let reopenMainWindow {
            reopenMainWindow()
            return true
        } else {
            // A restored windowless launch has not rendered ContentView, so
            // its openWindow action is unavailable. The application-level
            // Window command exists independently of a rendered scene.
            return MainWindowReopenCommandBridge.performReopenCommand()
        }
    }

}

struct ImageGalleryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    let modelContainer: ModelContainer
    let launchLanguage: Language

    // Shared settings instance used by the main window, settings window, and menu commands.
    @State var sharedSettings: UserSettings

    @State var showShortcutsSheet = false
    @State var startupRestoreReport: LibraryRestoreCoordinator.StartupReport?
    @State var webImportQueue = WebImportConfirmationQueue()
    @State var pendingWebPage: WebPageImportRequest?
    @State var queuedWebPages: [WebPageImportRequest] = []
    @State var webPageImportInProgress = false

    init() {
        let startup = ImageGalleryStartupCoordinator.prepare()
        modelContainer = startup.modelContainer
        launchLanguage = startup.launchLanguage
        _sharedSettings = State(initialValue: startup.settings)
        _startupRestoreReport = State(initialValue: startup.restoreReport)
    }

    var body: some Scene { bodyContent }
}
