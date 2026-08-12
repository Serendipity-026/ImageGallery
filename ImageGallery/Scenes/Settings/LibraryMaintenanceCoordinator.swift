import AppKit
import Foundation
import Observation
import SwiftData

/// Window-scoped owner for imperative library-maintenance work. SwiftUI binds
/// to its state and sends intents; panels, Finder, backup work, and restart
/// scheduling do not leak into settings row views.
@MainActor
@Observable
final class LibraryMaintenanceCoordinator {
    let settings: UserSettings
    let modelContainer: ModelContainer

    var backupProgress: Double?
    var reportMessage: String?
    var isHealthCheckPresented = false
    private(set) var backupTask: Task<Void, Never>?

    init(settings: UserSettings, modelContainer: ModelContainer) {
        self.settings = settings
        self.modelContainer = modelContainer
    }

    var isBackingUp: Bool { backupTask != nil }

    func startBackup() {
        do {
            try modelContainer.mainContext.save()
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "ImageGallery-\(Date.now.formatted(.iso8601.year().month().day())).\(LibraryBackupService.packageExtension)"
            panel.canCreateDirectories = true
            guard panel.runModal() == .OK, var destination = panel.url else { return }
            if destination.pathExtension != LibraryBackupService.packageExtension {
                destination.appendPathExtension(LibraryBackupService.packageExtension)
            }
            let preferences = try LibraryBackupPreferences.encode(from: AppRuntimeEnvironment.userDefaults())
            let root = AppRuntimeEnvironment.libraryBackupRoot()
            backupProgress = 0
            let accessed = destination.startAccessingSecurityScopedResource()
            backupTask = Task.detached { [weak self] in
                defer { if accessed { destination.stopAccessingSecurityScopedResource() } }
                do {
                    _ = try LibraryBackupService.createBackup(
                        libraryRoot: root,
                        destination: destination,
                        preferencesData: preferences,
                        isCancelled: { Task.isCancelled },
                        progress: { update in
                            let fraction = update.totalBytes == 0 ? 1 : Double(update.completedBytes) / Double(update.totalBytes)
                            Task { @MainActor in self?.backupProgress = fraction }
                        }
                    )
                    await MainActor.run { self?.reportMessage = Copy.settingsBackupComplete }
                } catch LibraryBackupService.ServiceError.cancelled {
                } catch {
                    await MainActor.run { self?.reportMessage = error.localizedDescription }
                }
                await MainActor.run {
                    self?.backupProgress = nil
                    self?.backupTask = nil
                }
            }
        } catch {
            reportMessage = error.localizedDescription
        }
    }

    func cancelBackup() { backupTask?.cancel() }

    func chooseRestoreAndQuit() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = Copy.settingsRestoreBackup
        guard panel.runModal() == .OK, let packageURL = panel.url else { return }
        let alert = NSAlert()
        alert.messageText = Copy.settingsRestoreConfirmTitle
        alert.informativeText = Copy.settingsRestoreConfirmMessage
        alert.alertStyle = .warning
        alert.addButton(withTitle: Copy.settingsRestoreAndQuit)
        alert.addButton(withTitle: Copy.cancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try LibraryRestoreCoordinator.scheduleRestore(
                packageURL: packageURL,
                libraryRoot: AppRuntimeEnvironment.libraryBackupRoot()
            )
            NSApp.terminate(nil)
        } catch {
            reportMessage = error.localizedDescription
        }
    }

    func revealDataFolder() { NSWorkspace.shared.activateFileViewerSelecting([dataFolderURL(create: true)]) }

    func revealLogsFolder() {
        let appSupport = dataFolderURL(create: true)
        let logs = appSupport.appendingPathComponent("Logs", isDirectory: true)
        let folder = FileManager.default.fileExists(atPath: logs.path) ? logs : appSupport
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    private func dataFolderURL(create: Bool) -> URL {
        let manager = FileManager.default
        guard let support = try? manager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: create
        ) else { return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true) }
        let folder = support.appendingPathComponent("ImageGallery", isDirectory: true)
        if create { try? manager.createDirectory(at: folder, withIntermediateDirectories: true) }
        return folder
    }
}
