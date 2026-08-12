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
        SettingsActionRow(
            title: Copy.settingsBackupTitle,
            description: Copy.settingsBackupSubtitle
        ) {
            HStack {
                if let progress = maintenance.backupProgress {
                    ProgressView(value: progress)
                        .frame(width: 90)
                        .accessibilityLabel(Copy.settingsBackupTitle)
                    Button {
                        maintenance.cancelBackup()
                    } label: {
                        SettingsActionLabel(title: Copy.settingsCancelBackup)
                    }
                        .accessibilityIdentifier("settingsCancelLibraryBackup")
                } else {
                    Button(action: maintenance.startBackup) {
                        SettingsActionLabel(title: Copy.settingsCreateBackup)
                    }
                        .accessibilityIdentifier("settingsCreateLibraryBackup")
                    Button(Copy.settingsRestoreBackup, action: maintenance.chooseRestoreAndQuit)
                        .settingsSecondaryActionStyle()
                        .accessibilityIdentifier("settingsRestoreLibraryBackup")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .alert(
            Copy.settingsBackupTitle,
            isPresented: Binding(
                get: { maintenance.reportMessage != nil },
                set: { if !$0 { maintenance.reportMessage = nil } }
            )
        ) {
            Button(Copy.ok) { maintenance.reportMessage = nil }
        } message: {
            Text(maintenance.reportMessage ?? "")
        }
    }

}

struct LibraryDiagnosticsSettingsSection: View {
    let modelContainer: ModelContainer
    let maintenance: LibraryMaintenanceCoordinator

    var body: some View {
        SettingsActionRow(
            title: Copy.settingsCategoryAdvancedSubtitle,
            description: Copy.settingsAdvancedOpenLogsSubtitle
        ) {
            HStack {
                Button {
                    maintenance.isHealthCheckPresented = true
                } label: {
                    SettingsActionLabel(title: Copy.libraryHealthCheckAction)
                }
                .accessibilityIdentifier("settingsLibraryHealthCheck")

                Button(Copy.settingsAdvancedOpenLogs) {
                    maintenance.revealLogsFolder()
                }
                .settingsSecondaryActionStyle()
                .accessibilityIdentifier("settingsOpenLogsButton")
            }
        }
        .sheet(isPresented: Bindable(maintenance).isHealthCheckPresented) {
            LibraryHealthCheckView(modelContainer: modelContainer)
        }
    }

}
