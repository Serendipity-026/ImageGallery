//
//  SettingsView+Advanced.swift
//  ImageGallery
//
//  高级分类设置页。只保留有完整生产执行路径的诊断动作。
//

import Foundation
import SwiftUI
import AppKit  // NSWorkspace 打开日志目录
import SwiftData

// MARK: - 图库维护
struct LibraryBackupSettingsSection: View {
    let settings: UserSettings
    let modelContainer: ModelContainer

    @State private var operationTask: Task<Void, Never>?
    @State private var progress: Double?
    @State private var reportMessage: String?

    var body: some View {
        SettingsActionRow(
            title: Copy.settingsBackupTitle,
            description: Copy.settingsBackupSubtitle
        ) {
            HStack {
                if let progress {
                    ProgressView(value: progress)
                        .frame(width: 90)
                        .accessibilityLabel(Copy.settingsBackupTitle)
                    Button {
                        operationTask?.cancel()
                    } label: {
                        SettingsActionLabel(title: Copy.settingsCancelBackup)
                    }
                        .accessibilityIdentifier("settingsCancelLibraryBackup")
                } else {
                    Button(action: createBackup) {
                        SettingsActionLabel(title: Copy.settingsCreateBackup)
                    }
                        .accessibilityIdentifier("settingsCreateLibraryBackup")
                    Button(Copy.settingsRestoreBackup, action: chooseRestore)
                        .settingsSecondaryActionStyle()
                        .accessibilityIdentifier("settingsRestoreLibraryBackup")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .alert(
            Copy.settingsBackupTitle,
            isPresented: Binding(
                get: { reportMessage != nil },
                set: { if !$0 { reportMessage = nil } }
            )
        ) {
            Button(Copy.ok) { reportMessage = nil }
        } message: {
            Text(reportMessage ?? "")
        }
    }

    private func createBackup() {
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
            progress = 0
            let accessed = destination.startAccessingSecurityScopedResource()
            operationTask = Task.detached {
                defer { if accessed { destination.stopAccessingSecurityScopedResource() } }
                do {
                    _ = try LibraryBackupService.createBackup(
                        libraryRoot: root,
                        destination: destination,
                        preferencesData: preferences,
                        isCancelled: { Task.isCancelled },
                        progress: { update in
                            let fraction = update.totalBytes == 0 ? 1 : Double(update.completedBytes) / Double(update.totalBytes)
                            Task { @MainActor in self.progress = fraction }
                        }
                    )
                    await MainActor.run { reportMessage = Copy.settingsBackupComplete }
                } catch LibraryBackupService.ServiceError.cancelled {
                    // Cancellation is an expected user action; staging cleanup is automatic.
                } catch {
                    await MainActor.run { reportMessage = error.localizedDescription }
                }
                await MainActor.run { progress = nil; operationTask = nil }
            }
        } catch {
            reportMessage = error.localizedDescription
        }
    }

    private func chooseRestore() {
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
}

struct LibraryDiagnosticsSettingsSection: View {
    let modelContainer: ModelContainer
    @State private var showingHealthCheck = false

    var body: some View {
        SettingsActionRow(
            title: Copy.settingsCategoryAdvancedSubtitle,
            description: Copy.settingsAdvancedOpenLogsSubtitle
        ) {
            HStack {
                Button {
                    showingHealthCheck = true
                } label: {
                    SettingsActionLabel(title: Copy.libraryHealthCheckAction)
                }
                .accessibilityIdentifier("settingsLibraryHealthCheck")

                Button(Copy.settingsAdvancedOpenLogs) {
                    openLogs()
                }
                .settingsSecondaryActionStyle()
                .accessibilityIdentifier("settingsOpenLogsButton")
            }
        }
        .sheet(isPresented: $showingHealthCheck) {
            LibraryHealthCheckView(modelContainer: modelContainer)
        }
    }

    private func openLogs() {
        let fm = FileManager.default
        let logsURL: URL
        if let appSupport = try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) {
            let candidate = appSupport.appendingPathComponent("ImageGallery/Logs", isDirectory: true)
            if fm.fileExists(atPath: candidate.path) {
                logsURL = candidate
            } else {
                logsURL = appSupport.appendingPathComponent("ImageGallery", isDirectory: true)
            }
        } else {
            logsURL = URL(fileURLWithPath: NSHomeDirectory())
        }
        try? fm.createDirectory(at: logsURL, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([logsURL])
    }
}
