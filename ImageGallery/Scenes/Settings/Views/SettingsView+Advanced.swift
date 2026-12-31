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
    let maintenance: LibraryMaintenanceCoordinator

    var body: some View {
        SettingsRow(
            title: Copy.Settings.settingsBackupRowTitle,
            description: Copy.Settings.settingsBackupSubtitle
        ) {
            if let progress = maintenance.backupProgress {
                MaterialProgressTrack(fraction: progress)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Copy.Settings.settingsBackupTitle)
                    .accessibilityValue(progressText(progress))
                Text(progressText(progress))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .accessibilityHidden(true)
                    .fixedSize()
                FormActionButton(
                    Copy.Settings.settingsCancelBackup,
                    emphasis: .secondary,
                    action: maintenance.cancelBackup
                )
                .fixedSize()
                .accessibilityIdentifier("settingsCancelLibraryBackup")
            } else {
                FormActionButton(
                    Copy.Settings.settingsCreateBackup,
                    emphasis: .primary,
                    action: maintenance.startBackup
                )
                .disabled(maintenance.restoreProgress != nil)
                .accessibilityIdentifier("settingsCreateLibraryBackup")
            }
        }
        .sheet(isPresented: Binding(
            get: { maintenance.reportMessage != nil },
            set: { if !$0 { maintenance.reportMessage = nil } }
        )) {
            AppInformationDialog(title: Copy.Settings.settingsBackupTitle, message: maintenance.reportMessage ?? "")
        }
    }
}

struct LibraryRestoreSettingsRow: View {
    let maintenance: LibraryMaintenanceCoordinator

    var body: some View {
        SettingsRow(
            title: Copy.Settings.settingsRestoreRowTitle,
            description: Copy.Settings.settingsRestoreConfirmMessage
        ) {
            if let progress = maintenance.restoreProgress {
                VStack(alignment: .trailing, spacing: Spacing.xsPlus) {
                    HStack {
                        MaterialProgressTrack(fraction: progress)
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel(Copy.Settings.settingsRestoreVerifying)
                            .accessibilityValue(progressText(progress))
                        Text(progressText(progress))
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .accessibilityHidden(true)
                            .fixedSize()
                        FormActionButton(
                            Copy.Settings.settingsCancelBackup,
                            emphasis: .secondary,
                            action: maintenance.cancelRestoreValidation
                        )
                        .fixedSize()
                        .accessibilityIdentifier("settingsCancelLibraryRestore")
                    }
                    Text(Copy.Settings.settingsRestoreVerifying)
                        .font(Typography.caption2)
                        .foregroundStyle(Surface.textSecondary)
                }
            } else {
                FormActionButton(
                    Copy.Settings.settingsRestoreBackup,
                    emphasis: .replacement,
                    action: maintenance.chooseRestoreAndQuit
                )
                .disabled(maintenance.backupProgress != nil)
                .accessibilityIdentifier("settingsRestoreLibraryBackup")
            }
        }
        .sheet(isPresented: Binding(
            get: { maintenance.pendingRestoreURL != nil },
            set: { if !$0 { maintenance.cancelRestoreConfirmation() } }
        )) {
            AppConfirmationDialog(
                title: Copy.Settings.settingsRestoreConfirmTitle,
                message: Copy.Settings.settingsRestoreConfirmMessage,
                actionTitle: Copy.Settings.settingsRestoreAndQuit,
                actionIdentifier: "confirmRestoreBackup",
                isDestructive: true,
                onConfirm: maintenance.confirmRestore
            )
        }
    }
}

private func progressText(_ progress: Double) -> String {
    MaterialProgressTrack.normalized(progress)?.formatted(.percent.precision(.fractionLength(0))) ?? ""
}

struct LibraryDiagnosticsSettingsSection: View {
    let modelContainer: ModelContainer
    let maintenance: LibraryMaintenanceCoordinator

    var body: some View {
        SettingsRow(
            title: Copy.Settings.settingsCategoryAdvancedSubtitle,
            description: Copy.Settings.settingsAdvancedOpenLogsSubtitle
        ) {
            FormActionButton(
                Copy.Feedback.libraryHealthCheckAction,
                emphasis: .primary
            ) {
                maintenance.isHealthCheckPresented = true
            }
            .accessibilityIdentifier("settingsLibraryHealthCheck")

            FormActionButton(
                Copy.Settings.settingsAdvancedOpenLogs,
                emphasis: .secondary,
                action: maintenance.revealLogsFolder
            )
            .accessibilityIdentifier("settingsOpenLogsButton")
        }
        .sheet(isPresented: Bindable(maintenance).isHealthCheckPresented) {
            LibraryHealthCheckView(modelContainer: modelContainer)
        }
    }
}
