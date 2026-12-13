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
            title: Copy.settingsBackupTitle,
            description: Copy.settingsBackupSubtitle
        ) {
            HStack {
                if let progress = maintenance.backupProgress {
                    ProgressView(value: progress)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(Copy.settingsBackupTitle)
                        .accessibilityValue(progressText(progress))
                    Text(progressText(progress))
                        .font(Typography.captionMono)
                        .foregroundStyle(Surface.textSecondary)
                        .accessibilityHidden(true)
                        .fixedSize()
                    SettingsActionButton(
                        Copy.settingsCancelBackup,
                        emphasis: .secondary,
                        action: maintenance.cancelBackup
                    )
                    .fixedSize()
                    .accessibilityIdentifier("settingsCancelLibraryBackup")
                } else if let progress = maintenance.restoreProgress {
                    VStack(alignment: .trailing, spacing: Spacing.xsPlus) {
                        HStack {
                            ProgressView(value: progress)
                                .frame(maxWidth: .infinity)
                                .accessibilityLabel(Copy.settingsRestoreVerifying)
                                .accessibilityValue(progressText(progress))
                            Text(progressText(progress))
                                .font(Typography.captionMono)
                                .foregroundStyle(Surface.textSecondary)
                                .accessibilityHidden(true)
                                .fixedSize()
                            SettingsActionButton(
                                Copy.settingsCancelBackup,
                                emphasis: .secondary,
                                action: maintenance.cancelRestoreValidation
                            )
                            .fixedSize()
                            .accessibilityIdentifier("settingsCancelLibraryRestore")
                        }
                        Text(Copy.settingsRestoreVerifying)
                            .font(Typography.caption2)
                            .foregroundStyle(Surface.textSecondary)
                    }
                } else {
                    SettingsActionButton(
                        Copy.settingsCreateBackup,
                        emphasis: .primary,
                        action: maintenance.startBackup
                    )
                    .accessibilityIdentifier("settingsCreateLibraryBackup")
                    SettingsActionButton(
                        Copy.settingsRestoreBackup,
                        emphasis: .secondary,
                        action: maintenance.chooseRestoreAndQuit
                    )
                    .accessibilityIdentifier("settingsRestoreLibraryBackup")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .sheet(isPresented: Binding(
            get: { maintenance.pendingRestoreURL != nil },
            set: { if !$0 { maintenance.cancelRestoreConfirmation() } }
        )) {
            AppConfirmationDialog(
                title: Copy.settingsRestoreConfirmTitle,
                message: Copy.settingsRestoreConfirmMessage,
                actionTitle: Copy.settingsRestoreAndQuit,
                actionIdentifier: "confirmRestoreBackup",
                isDestructive: true,
                onConfirm: maintenance.confirmRestore
            )
        }
        .sheet(isPresented: Binding(
                get: { maintenance.reportMessage != nil },
                set: { if !$0 { maintenance.reportMessage = nil } }
            )) {
            AppInformationDialog(title: Copy.settingsBackupTitle, message: maintenance.reportMessage ?? "")
        }
    }

    private func progressText(_ progress: Double) -> String {
        let normalized = min(max(progress, 0), 1)
        return normalized.formatted(.percent.precision(.fractionLength(0)))
    }

}

struct LibraryDiagnosticsSettingsSection: View {
    let modelContainer: ModelContainer
    let maintenance: LibraryMaintenanceCoordinator

    var body: some View {
        SettingsRow(
            title: Copy.settingsCategoryAdvancedSubtitle,
            description: Copy.settingsAdvancedOpenLogsSubtitle
        ) {
            HStack {
                SettingsActionButton(
                    Copy.libraryHealthCheckAction,
                    emphasis: .primary
                ) {
                    maintenance.isHealthCheckPresented = true
                }
                .accessibilityIdentifier("settingsLibraryHealthCheck")

                SettingsActionButton(
                    Copy.settingsAdvancedOpenLogs,
                    emphasis: .secondary,
                    action: maintenance.revealLogsFolder
                )
                .accessibilityIdentifier("settingsOpenLogsButton")
            }
        }
        .sheet(isPresented: Bindable(maintenance).isHealthCheckPresented) {
            LibraryHealthCheckView(modelContainer: modelContainer)
        }
    }

}
