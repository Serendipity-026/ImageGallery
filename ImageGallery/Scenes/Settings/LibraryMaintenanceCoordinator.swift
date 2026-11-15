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
    private struct BackupInput: Sendable {
        let preferences: Data
        let libraryRoot: URL
        let databaseURL: URL
    }

    let settings: UserSettings
    let modelContainer: ModelContainer

    var backupProgress: Double?
    var restoreProgress: Double?
    var reportMessage: String?
    var isHealthCheckPresented = false
    private(set) var backupTask: Task<Void, Never>?
    private(set) var restoreTask: Task<Void, Never>?

    init(settings: UserSettings, modelContainer: ModelContainer) {
        self.settings = settings
        self.modelContainer = modelContainer
    }

    var isBackingUp: Bool { backupTask != nil }
    var isVerifyingRestore: Bool { restoreTask != nil }

    func startBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "ImageGallery-\(Date.now.formatted(.iso8601.year().month().day())).\(LibraryBackupService.packageExtension)"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, var destination = panel.url else { return }
        if destination.pathExtension != LibraryBackupService.packageExtension {
            destination.appendPathExtension(LibraryBackupService.packageExtension)
        }
        backupProgress = 0
        let accessed = destination.startAccessingSecurityScopedResource()
        backupTask = Task.detached { [weak self] in
            defer { if accessed { destination.stopAccessingSecurityScopedResource() } }
            guard LibraryBackupActivity.begin() else {
                await MainActor.run {
                    self?.reportMessage = "A library backup is already in progress."
                    self?.backupProgress = nil
                    self?.backupTask = nil
                }
                return
            }
            defer { LibraryBackupActivity.end() }
            do {
                guard !Task.isCancelled else { throw LibraryBackupService.ServiceError.cancelled }
                let input = try await MainActor.run { [weak self] () throws -> BackupInput in
                    guard let self else { throw CancellationError() }
                    try self.modelContainer.mainContext.save()
                    return BackupInput(
                        preferences: try LibraryBackupPreferences.encode(from: AppRuntimeEnvironment.userDefaults()),
                        libraryRoot: AppRuntimeEnvironment.libraryBackupRoot(),
                        databaseURL: AppRuntimeEnvironment.persistentStoreURL()
                    )
                }
                _ = try LibraryBackupService.createBackup(
                    libraryRoot: input.libraryRoot,
                    destination: destination,
                    databaseURL: input.databaseURL,
                    preferencesData: input.preferences,
                    isCancelled: { Task.isCancelled },
                    progress: { update in
                        let fraction = update.totalBytes == 0 ? 1 : Double(update.completedBytes) / Double(update.totalBytes)
                        Task { @MainActor in self?.backupProgress = fraction }
                    }
                )
                await MainActor.run { self?.reportMessage = Copy.settingsBackupComplete }
            } catch LibraryBackupService.ServiceError.cancelled, is CancellationError {
                await MainActor.run { self?.reportMessage = Copy.settingsBackupCancelled }
            } catch {
                await MainActor.run { self?.reportMessage = error.localizedDescription }
            }
            await MainActor.run {
                self?.backupProgress = nil
                self?.backupTask = nil
            }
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
        startRestoreValidation(packageURL: packageURL)
    }

    func cancelRestoreValidation() { restoreTask?.cancel() }

    private func startRestoreValidation(packageURL: URL) {
        guard restoreTask == nil else { return }
        let libraryRoot = AppRuntimeEnvironment.libraryBackupRoot()
        restoreProgress = 0
        restoreTask = Task.detached { [weak self] in
            do {
                try LibraryRestoreCoordinator.scheduleRestore(
                    packageURL: packageURL,
                    libraryRoot: libraryRoot,
                    isCancelled: { Task.isCancelled },
                    progress: { update in
                        let fraction = update.totalBytes == 0
                            ? 1
                            : Double(update.completedBytes) / Double(update.totalBytes)
                        Task { @MainActor in self?.restoreProgress = fraction }
                    }
                )
                guard !Task.isCancelled else {
                    LibraryRestoreCoordinator.cancelScheduledRestore(libraryRoot: libraryRoot)
                    await MainActor.run {
                        self?.reportMessage = Copy.settingsRestoreValidationCancelled
                        self?.restoreProgress = nil
                        self?.restoreTask = nil
                    }
                    return
                }
                await MainActor.run {
                    guard !Task.isCancelled else {
                        LibraryRestoreCoordinator.cancelScheduledRestore(libraryRoot: libraryRoot)
                        self?.reportMessage = Copy.settingsRestoreValidationCancelled
                        self?.restoreProgress = nil
                        self?.restoreTask = nil
                        return
                    }
                    self?.restoreProgress = nil
                    self?.restoreTask = nil
                    NSApp.terminate(nil)
                }
            } catch LibraryBackupService.ServiceError.cancelled {
                await MainActor.run {
                    self?.reportMessage = Copy.settingsRestoreValidationCancelled
                    self?.restoreProgress = nil
                    self?.restoreTask = nil
                }
            } catch is CancellationError {
                await MainActor.run {
                    self?.reportMessage = Copy.settingsRestoreValidationCancelled
                    self?.restoreProgress = nil
                    self?.restoreTask = nil
                }
            } catch {
                await MainActor.run {
                    self?.reportMessage = error.localizedDescription
                    self?.restoreProgress = nil
                    self?.restoreTask = nil
                }
            }
        }
    }

    func revealDataFolder() {
        let fileManager = FileManager.default
        let managedLibrary = dataFolderURL(create: true)
        let database = AppRuntimeEnvironment.persistentStoreURL()
        let locations = [managedLibrary, database].filter {
            fileManager.fileExists(atPath: $0.path)
        }
        NSWorkspace.shared.activateFileViewerSelecting(
            locations.isEmpty ? [managedLibrary] : locations
        )
    }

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
