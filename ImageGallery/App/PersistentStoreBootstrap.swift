import AppKit
import SwiftData
import os

enum PersistentStoreBootstrap {
    private enum FailureAction {
        case retry
        case quit
    }

    /// Never resets, moves, or deletes a store merely because opening failed.
    static func openCurrentStore() -> ModelContainer {
        let schema = Schema(versionedSchema: ImageGallerySchemaV4.self)
        let configuration = AppRuntimeEnvironment.modelConfiguration()
        while true {
            do {
                return try ModelContainer(
                    for: schema,
                    migrationPlan: ImageGalleryMigrationPlan.self,
                    configurations: configuration
                )
            } catch {
                Logger.app.error(
                    "ModelContainer 启动失败，未修改现有存储: \(String(describing: error), privacy: .private)"
                )
                switch showFailureAlert(error: error, storeURL: configuration.url) {
                case .retry:
                    continue
                case .quit:
                    terminate(after: error)
                }
            }
        }
    }

    private static func showFailureAlert(
        error: Error,
        storeURL: URL
    ) -> FailureAction {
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

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            NSWorkspace.shared.activateFileViewerSelecting([storeURL])
            return .quit
        case .alertSecondButtonReturn:
            return .retry
        default:
            return .quit
        }
    }

    private static func terminate(after error: Error) -> Never {
        Logger.app.critical(
            "无法创建 ModelContainer，终止应用: \(String(describing: error), privacy: .private)"
        )
        NSApp.terminate(nil)
        Darwin.exit(EXIT_FAILURE)
    }
}
