//
//  ImageGalleryApp.swift
//  ImageGallery
//
//  应用入口。注册 SwiftData 容器、设置 AppDelegate、加 View 菜单。
//

import SwiftUI
import AppKit
import SwiftData
import os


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

@main
struct ImageGalleryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    let modelContainer: ModelContainer
    let launchLanguage: Language

    // Shared settings instance used by the main window, settings window, and menu commands.
    @State var sharedSettings: UserSettings

    @State var showShortcutsSheet = false

    init() {
        AppRuntimeEnvironment.resetUnitTestUserDefaults()
        if AppRuntimeEnvironment.isUITestLaunchRequested(),
           !AppRuntimeEnvironment.isUITesting() {
            Self.terminateForInvalidUITestConfiguration()
        }
        let settings = UserSettings(defaults: AppRuntimeEnvironment.userDefaults())
        if let language = AppRuntimeEnvironment.uiTestLanguageOverride() {
            settings.appLanguage = language
        }
        if let appearance = AppRuntimeEnvironment.uiTestAppearanceOverride() {
            settings.appAppearanceMode = appearance
        }
        launchLanguage = AppLanguageActivationPolicy.launchLanguage(from: settings)
        _sharedSettings = State(initialValue: settings)

        // Use the explicit versioned schema so future migrations stay controlled.
        let schema = Schema(versionedSchema: ImageGallerySchemaV2.self)
        modelContainer = Self.openPersistentContainer(
            schema: schema,
            configuration: AppRuntimeEnvironment.modelConfiguration()
        )
        if let request = AppRuntimeEnvironment.performanceFixtureRequest() {
            Self.handlePerformanceFixtureAndExit(
                action: request.action,
                count: request.count,
                seed: request.seed,
                modelContainer: modelContainer
            )
        }
        if AppRuntimeEnvironment.shouldRunStartupRecovery() {
            let recovery = ImportOperationJournal.recoverIncompleteOperations(
                storage: .shared,
                modelContext: modelContainer.mainContext
            )
            if recovery.recoveredOperations > 0 || recovery.retainedOperations > 0 {
                Self.logger.info(
                    "导入恢复完成: operations=\(recovery.recoveredOperations, privacy: .public) deleted=\(recovery.deletedOrphanFiles, privacy: .public) retained=\(recovery.retainedOperations, privacy: .public)"
                )
            }
            let fileOperationRecovery = FileOperationRecoveryJournal.recoverIncompleteOperations(
                storage: .shared,
                modelContext: modelContainer.mainContext
            )
            if fileOperationRecovery.recoveredOperations > 0 || fileOperationRecovery.retainedOperations > 0 {
                Self.logger.info(
                    "文件操作恢复完成: operations=\(fileOperationRecovery.recoveredOperations, privacy: .public) retained=\(fileOperationRecovery.retainedOperations, privacy: .public)"
                )
            }
        }
    }

    /// Never reset, move, or delete a store merely because opening it failed.
    /// The user must recover or deliberately rebuild through a future recovery tool.
    private static func openPersistentContainer(
        schema: Schema,
        configuration: ModelConfiguration
    ) -> ModelContainer {
        while true {
            do {
                return try ModelContainer(
                    for: schema,
                    migrationPlan: ImageGalleryMigrationPlan.self,
                    configurations: configuration
                )
            } catch {
                logger.error("ModelContainer 启动失败，未修改现有存储: \(String(describing: error), privacy: .public)")
                switch showStoreFailureAlert(error: error, storeURL: configuration.url) {
                case .retry:
                    continue
                case .quit:
                    terminateAfterStoreFailure(error)
                }
            }
        }
    }

    /// NSAlert GUI 提示，让用户查看原始存储或在排障后重试。
    private static func showStoreFailureAlert(error: Error, storeURL: URL) -> StoreFailureAction {
        let alert = NSAlert()
        alert.messageText = Copy.storeStartupFailedTitle
        alert.informativeText = Copy.storeStartupFailedMessage(
            error: error.localizedDescription,
            path: storeURL.path
        )
        alert.alertStyle = .critical
        alert.addButton(withTitle: Copy.revealInFinder)
        alert.addButton(withTitle: Copy.storageRetry)
        alert.addButton(withTitle: Copy.databaseInitQuit)
        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            NSWorkspace.shared.activateFileViewerSelecting([storeURL])
            return .quit
        case .alertSecondButtonReturn:
            return .retry
        case .alertThirdButtonReturn:
            return .quit
        default:
            return .quit
        }
    }

    /// Ends the process after all storage recovery options have failed.
    /// `NSApplication.terminate` can be vetoed by app delegates, so the
    /// process exit is the final non-crashing fallback for this impossible
    /// initialization state.
    private static func terminateAfterStoreFailure(_ error: Error) -> Never {
        Self.logger.critical("无法创建任何 ModelContainer，终止应用: \(String(describing: error), privacy: .public)")
        NSApp.terminate(nil)
        Darwin.exit(EXIT_FAILURE)
    }

    private static func terminateForInvalidUITestConfiguration() -> Never {
        logger.critical("拒绝使用无效的 UI 测试存储配置，以保护默认图库: \(AppRuntimeEnvironment.uiTestConfigurationSummary(), privacy: .public)")
        Darwin.exit(EXIT_FAILURE)
    }

    private enum StoreFailureAction {
        case retry
        case quit
    }

    private static let logger = Logger.app

    private static func handlePerformanceFixtureAndExit(
        action: String,
        count: Int,
        seed: UInt64,
        modelContainer: ModelContainer
    ) -> Never {
        guard let root = AppRuntimeEnvironment.storageRoot() else {
            logger.critical("拒绝生成性能 fixture：隔离目录无效")
            Darwin.exit(EXIT_FAILURE)
        }
        do {
            let configuration = try LargeLibraryFixtureConfiguration(photoCount: count, seed: seed)
            let manifest: LargeLibraryFixtureManifest
            if action == "prepare" {
                manifest = try LargeLibraryFixtureBuilder.build(
                    configuration: configuration,
                    root: root,
                    modelContainer: modelContainer
                )
            } else {
                manifest = try LargeLibraryFixtureBuilder.verify(
                    configuration: configuration,
                    root: root,
                    modelContainer: modelContainer
                )
            }
            logger.info(
                "性能 fixture 操作完成: action=\(action, privacy: .public) profile=\(manifest.profileID, privacy: .public) photos=\(manifest.photoCount, privacy: .public) digest=\(manifest.logicalDigest, privacy: .public)"
            )
            if action == "verify" {
                let verificationURL = root.appendingPathComponent("verification.json")
                let payload = Data("{\"verified\":true,\"profileID\":\"\(manifest.profileID)\",\"logicalDigest\":\"\(manifest.logicalDigest)\"}\n".utf8)
                try payload.write(to: verificationURL, options: .atomic)
            }
            Darwin.exit(EXIT_SUCCESS)
        } catch {
            logger.critical("性能 fixture 生成失败: \(error.localizedDescription, privacy: .public)")
            Darwin.exit(EXIT_FAILURE)
        }
    }

    var body: some Scene { bodyContent }
}
