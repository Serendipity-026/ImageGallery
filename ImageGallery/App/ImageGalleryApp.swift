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
    @State var sharedSettings = UserSettings()

    @State var showShortcutsSheet = false

    init() {
        if let bundleID = Bundle.main.bundleIdentifier {
            AppDelegate.removeSavedApplicationState(bundleID: bundleID)
        }

        // UI tests must reset the store before ModelContainer opens SQLite handles.
        if ProcessInfo.processInfo.arguments.contains("-uitest-reset-store") {
            let config = ModelConfiguration()
            let fm = FileManager.default
            try? fm.removeItem(at: config.url)
            try? fm.removeItem(at: config.url.appendingPathExtension("shm"))
            try? fm.removeItem(at: config.url.appendingPathExtension("wal"))
            NSLog("reset SwiftData store at \(config.url) for XCUITest before ModelContainer")
        }

        // Use the explicit versioned schema so future migrations stay controlled.
        let schema = Schema(versionedSchema: ImageGallerySchemaV2.self)
        // ModelConfiguration() 默认值：sqlite store 在 Application Support/ 目录
        let config = ModelConfiguration()
        // SwiftData 损坏或 schema 不兼容时，先备份旧 store，再尝试重建空 store。
        // 二次失败才进入 GUI 提示和 in-memory placeholder 路径。
        do {
            modelContainer = try ModelContainer(
                for: schema,
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: config
            )
        } catch {
            // ModelContainer 启动失败时先备份再重置，避免静默丢用户元数据。
            Self.logger.error("ModelContainer 启动失败, 尝试重置 store: \(String(describing: error))")
            // SQLite WAL 模式下 .store / .store-shm / .store-wal 必须作为一个单元备份。
            let backupBase = config.url.deletingPathExtension()
                .appendingPathExtension("bak-\(Self.timestamp())")
            let backupURL = backupBase.appendingPathExtension(config.url.pathExtension)
            do {
                try FileManager.default.moveItem(at: config.url, to: backupURL)
                // 同步备份 .shm 和 .wal (如果存在)。
                let shmURL = config.url.appendingPathExtension("shm")
                let walURL = config.url.appendingPathExtension("wal")
                let shmBackup = backupBase.appendingPathExtension("store-shm")
                let walBackup = backupBase.appendingPathExtension("store-wal")
                try? FileManager.default.moveItem(at: shmURL, to: shmBackup)
                try? FileManager.default.moveItem(at: walURL, to: walBackup)
                Self.logger.warning("Store 三件套备份到 \(backupBase.lastPathComponent).* — 可手动恢复")
            } catch {
                Self.logger.error("Store 备份失败: \(error.localizedDescription, privacy: .public) — 继续重置 (无备份兜底)")
                // 备份失败时也要清孤儿 .shm/.wal，避免第二次打开仍撞旧 WAL state。
                try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
                try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
            }
            // 重建空 store；此时 .store + .shm + .wal 已经备份或清理。
            do {
                modelContainer = try ModelContainer(
                    for: schema,
                    migrationPlan: ImageGalleryMigrationPlan.self,
                    configurations: config
                )
                Self.logger.warning("ModelContainer 重置成功, 旧 store 已备份为 .bak-* — 上次 import 数据需重新导入 (原始文件在 Finder 里)")
            } catch {
                // 重置后仍失败时显示同步 NSAlert；如果用户选择继续，用 in-memory placeholder 顶替。
                Self.logger.critical("ModelContainer 重置后仍失败 (OS-level 完全不可用): \(String(describing: error), privacy: .public)")
                Self.showStoreFailureAlert(error: error, backupURL: backupURL)
                // 用 in-memory 仅读的 placeholder container 顶替, 阻止后续 modelContext 操作 crash
                // 用户仍可浏览 UI (空 library), 但导入/保存会失败并弹 toast
                do {
                    modelContainer = try ModelContainer(
                        for: schema,
                        migrationPlan: ImageGalleryMigrationPlan.self,
                        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                    )
                    Self.logger.error("用 in-memory placeholder container 顶替失败 store — 用户可浏览但无法保存")
                } catch {
                    // A second in-memory failure is unrecoverable, but must not crash with fatalError.
                    Self.terminateAfterStoreFailure(error)
                }
            }
        }
    }

    /// NSAlert GUI 提示，让用户看到具体错误和备份位置。
    /// 同步运行在 init 中；Continue 会使用 in-memory placeholder 继续启动。
    private static func showStoreFailureAlert(error: Error, backupURL: URL) {
        let alert = NSAlert()
        alert.messageText = "无法启动 ImageGallery"
        alert.informativeText = "SwiftData 存储损坏, 重置后仍失败.\n\n错误: \(error.localizedDescription)\n\n备份位置: \(backupURL.path)\n\n请在 Finder 中查看备份, 或联系开发者."
        alert.alertStyle = .critical
        // Reveal 不退出；Continue 使用 in-memory placeholder；OK 显式退出。
        alert.addButton(withTitle: "Reveal Backup in Finder")
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "OK")
        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            // Reveal — 打开 Finder, 不退出, init 用 placeholder container 顶替
            NSWorkspace.shared.activateFileViewerSelecting([backupURL])
        case .alertSecondButtonReturn:
            // Continue — 静默继续, init 用 placeholder container 顶替 (不退出)
            Self.logger.warning("用户选择 Continue — 用 placeholder container 继续")
        case .alertThirdButtonReturn:
            // OK — 用户主动选择退出。
            Self.terminateAfterStoreFailure(error)
        default:
            break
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

    /// 时间戳 helper (YYYYMMDD-HHmmss)，用于生成不冲突的备份文件名。
    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: Date())
    }

    private static let logger = Logger.app

    var body: some Scene { bodyContent }
}
