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


// AppDelegate handles app lifecycle, window frame persistence, URL scheme
// routing, and process-level observers through focused extensions.
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {  // access-scan: ignore nsobject_mainactor_missing AppKit NSObject 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效
    // Retained so applicationWillTerminate can unregister it.
    var accessibilityObserverToken: NSObjectProtocol?

}

@main
struct ImageGalleryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    let modelContainer: ModelContainer

    // Shared settings instance used by the main window, settings window, and menu commands.
    @State var sharedSettings: UserSettings

    @State var showShortcutsSheet = false

    init() {
        if AppRuntimeEnvironment.isUITestLaunchRequested(),
           !AppRuntimeEnvironment.isUITesting() {
            Self.terminateForInvalidUITestConfiguration()
        }
        _sharedSettings = State(initialValue: UserSettings(defaults: AppRuntimeEnvironment.userDefaults()))

        if !AppRuntimeEnvironment.isUITesting(),
           let bundleID = Bundle.main.bundleIdentifier {
            AppDelegate.removeSavedApplicationState(bundleID: bundleID)
        }

        // Use the explicit versioned schema so future migrations stay controlled.
        let schema = Schema(versionedSchema: ImageGallerySchemaV2.self)
        modelContainer = Self.openPersistentContainer(
            schema: schema,
            configuration: AppRuntimeEnvironment.modelConfiguration()
        )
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
        alert.messageText = "无法启动 ImageGallery"
        alert.informativeText = "无法打开图库数据库；为保护数据，ImageGallery 没有修改、移动或重置任何文件。\n\n错误: \(error.localizedDescription)\n\n数据库位置：\(storeURL.path)\n\n请先备份该目录、检查磁盘和权限，或联系支持人员。"
        alert.alertStyle = .critical
        alert.addButton(withTitle: "在 Finder 中显示")
        alert.addButton(withTitle: "重试")
        alert.addButton(withTitle: "退出")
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

    var body: some Scene { bodyContent }
}
