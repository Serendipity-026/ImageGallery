import AppKit
import SwiftData
import os

enum PersistentStoreBootstrap {
    private static var libraryInstanceLock: LibraryInstanceLock?

    /// Must run before recovery, restore, migration, or any persistent open.
    /// Unit hosts use an in-memory store; isolated review roots still lock.
    static func acquireLibraryInstanceAccess() {
        guard !AppRuntimeEnvironment.isUnitTesting(), libraryInstanceLock == nil else { return }
        while true {
            do {
                libraryInstanceLock = try LibraryInstanceLock.acquire(root: AppRuntimeEnvironment.libraryBackupRoot())
                return
            } catch {
                Logger.app.error("无法取得图库实例锁: \(String(describing: error), privacy: .private)")
                let occupied = (error as? LibraryInstanceLock.LockError) == .inUse
                let alert = NSAlert()
                alert.messageText = occupied ? Copy.Feedback.libraryInUseTitle : Copy.Feedback.libraryLockFailedTitle
                alert.informativeText = occupied ? Copy.Feedback.libraryInUseMessage : Copy.Feedback.libraryLockFailedMessage
                alert.alertStyle = .warning
                alert.addButton(withTitle: Copy.Feedback.storageRetry)
                alert.addButton(withTitle: Copy.Feedback.databaseInitQuit)
                guard alert.runModal() == .alertFirstButtonReturn else { terminate(after: error) }
            }
        }
    }

    private enum FailureAction {
        case retry
        case quit
    }

    /// Recovery must precede even creation of a new store. On an unresolved
    /// journal, stop normal startup so it cannot hide a displaced library.
    @discardableResult
    static func resolveRestoreTransaction(commit: Bool) -> Bool {
        let root = AppRuntimeEnvironment.libraryBackupRoot()
        var preferencesRestored = true
        func finishPreferences() throws {
            preferencesRestored = try LibraryRestoreCoordinator.finishPreferences(
                root: root, defaults: AppRuntimeEnvironment.userDefaults()
            )
        }
        while true {
            do {
                if commit { try LibraryRestoreTransaction.commit(root: root, onCommitted: finishPreferences) }
                else { try LibraryRestoreTransaction.recover(root: root, onCommitted: finishPreferences) }
                return preferencesRestored
            } catch {
                Logger.app.error("Restore transaction could not complete: \(error.localizedDescription, privacy: .private)")
                let alert = NSAlert()
                alert.messageText = Copy.Feedback.storeStartupFailedTitle
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .critical
                alert.addButton(withTitle: Copy.Feedback.storageRetry)
                alert.addButton(withTitle: Copy.Feedback.databaseInitQuit)
                guard alert.runModal() == .alertFirstButtonReturn else {
                    terminate(after: error)
                }
            }
        }
    }

    /// Never resets, moves, or deletes a store merely because opening failed.
    static func openCurrentStore() -> ModelContainer {
        let schema = Schema(versionedSchema: ImageGalleryCurrentSchema.self)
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
        alert.messageText = Copy.Feedback.storeStartupFailedTitle
        alert.informativeText = Copy.Feedback.storeStartupFailedMessage(
            error: error.localizedDescription,
            path: storeURL.path
        )
        alert.alertStyle = .critical
        alert.addButton(withTitle: Copy.Navigation.revealInFinder)
        alert.addButton(withTitle: Copy.Feedback.storageRetry)
        alert.addButton(withTitle: Copy.Feedback.databaseInitQuit)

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
