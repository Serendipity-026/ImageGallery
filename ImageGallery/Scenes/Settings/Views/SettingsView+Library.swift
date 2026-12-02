//
//  SettingsView+Library.swift
//  ImageGallery
//
//  图库分类设置页。只展示已接入生产导入路径的默认来源文件夹。
//

import os  // Logger.app
import Foundation
import SwiftUI
import AppKit
import SwiftData
import UniformTypeIdentifiers  // .folder

// MARK: - 图库
struct LibrarySettingsView: View {
    @Bindable var settings: UserSettings
    let modelContainer: ModelContainer
    let maintenance: LibraryMaintenanceCoordinator
    let onRequestResetLibrary: () -> Void
    @State private var showingImportLocationPanel = false
    @State private var importLocationErrorMessage: String?

    var body: some View {
        SettingsPane(title: SettingsCategory.library.title) {
            SettingsSection(Copy.settingsGroupFileLocations) {
                SettingsRow(
                    title: Copy.settingsDataLocationTitle,
                    description: Copy.settingsDataLocationSubtitle,
                    showsDivider: true
                ) {
                    LibraryPathValue(
                        display: Self.dataFolderDisplayPath(),
                        fullPath: Self.dataFolderPath()
                    )
                    SettingsActionButton(
                        Copy.settingsShowInFinder,
                        emphasis: .secondary,
                        action: maintenance.revealDataFolder
                    )
                    .fixedSize()
                    .accessibilityIdentifier("settingsRevealDataFolderButton")
                }

                SettingsRow(
                    title: Copy.settingsLibrarySaveLocationTitle,
                    description: Copy.settingsLibrarySaveLocationSubtitle,
                ) {
                    LibraryPathValue(
                        display: currentImportLocationDisplay,
                        fullPath: currentImportLocationHelp
                    )
                    SettingsActionButton(
                        Copy.settingsImportLocationChooseButton,
                        // Choosing a source only opens the system picker; it
                        // is not the page's immediate commitment. Keep the
                        // prominent treatment for the actual backup action
                        // below so the settings page retains one clear focus.
                        emphasis: .secondary
                    ) {
                        showingImportLocationPanel = true
                    }
                    .fixedSize()
                    .accessibilityIdentifier("settingsChooseImportFolderButton")
                    if settings.importLocationResolvedPath != nil || settings.importLocationBookmark != nil || settings.defaultImportLocation != nil {
                        SettingsActionButton(
                            Copy.settingsImportLocationClearButton,
                            emphasis: .secondary
                        ) {
                            settings.importLocationBookmark = nil
                            settings.importLocationResolvedPath = nil
                            settings.defaultImportLocation = nil
                        }
                        .fixedSize()
                        .accessibilityIdentifier("settingsClearImportFolderButton")
                    }
                }
            }

            // 保留时长此前只存在于设置模型和持久化里，界面上没有入口：
            // 用户看到「30 天后自动清除」，却没有任何地方能改这个 30。
            SettingsSection(Copy.settingsCategoryTrash) {
                SettingsRow(
                    title: Copy.settingsRetentionTitle,
                    description: Copy.settingsRetentionSubtitle
                ) {
                    Picker("", selection: $settings.appTrashRetentionDays) {
                        ForEach(TrashRetentionDays.allCases) { days in
                            Text(days.displayName).tag(days)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsRetentionTitle)
                    .accessibilityIdentifier("settingsTrashRetentionPicker")
                }
            }

            SettingsSection(Copy.settingsGroupMaintenance) {
                LibraryBackupSettingsSection(
                    maintenance: maintenance
                )
            }

            SettingsSection(Copy.settingsCategoryAdvanced) {
                SettingsAdvancedVisibilityRow(isEnabled: $settings.showsAdvancedSettings)

                if settings.showsAdvancedSettings {
                    LibraryDiagnosticsSettingsSection(
                        modelContainer: modelContainer,
                        maintenance: maintenance
                    )
                }
            }

            SettingsSection(Copy.settingsCategoryRecovery) {
                SettingsRow(
                    title: Copy.settingsResetLibraryLabel,
                    description: Copy.settingsResetLibraryDescription
                ) {
                    SettingsActionButton(
                        Copy.settingsResetLibraryAction,
                        emphasis: .secondary,
                        action: onRequestResetLibrary
                    )
                    .accessibilityIdentifier("settingsResetLibraryButton")
                }
            }
        }
        .fileImporter(
            isPresented: $showingImportLocationPanel,
            allowedContentTypes: [.folder]
        ) { result in
            if case .success(let url) = result {
                do {
                    let bookmark = try SecurityScopedBookmark.create(url: url)
                    settings.importLocationBookmark = bookmark
                    settings.importLocationResolvedPath = url.path
                    settings.defaultImportLocation = nil
                } catch {
                    Logger.app.error("SecurityScopedBookmark.create 失败: \(String(describing: error), privacy: .private)")
                    importLocationErrorMessage = error.localizedDescription
                }
            } else if case .failure(let error) = result,
                      (error as? CocoaError)?.code != .userCancelled {
                importLocationErrorMessage = error.localizedDescription
            }
        }
        .alert(
            Copy.importLocationMissingTitle,
            isPresented: Binding(
                get: { importLocationErrorMessage != nil },
                set: { if !$0 { importLocationErrorMessage = nil } }
            )
        ) {
            Button(Copy.ok) { importLocationErrorMessage = nil }
        } message: {
            Text(importLocationErrorMessage ?? Copy.importLocationMissingMessage)
        }
    }

    // 显示优先级: resolvedPath > 旧 string > 空
    private var currentImportLocationDisplay: String {
        if let resolved = settings.importLocationResolvedPath, !resolved.isEmpty {
            return (resolved as NSString).lastPathComponent.isEmpty ? resolved : (resolved as NSString).lastPathComponent
        }
        if let urlString = settings.defaultImportLocation,
           let url = URL(string: urlString) {
            return url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
        }
        return Copy.settingsImportLocationEmpty
    }

    private var currentImportLocationHelp: String {
        if let resolved = settings.importLocationResolvedPath, !resolved.isEmpty {
            return resolved
        }
        if let urlString = settings.defaultImportLocation,
           let url = URL(string: urlString) {
            return url.path
        }
        return Copy.settingsImportLocationEmpty
    }

    private static func dataFolderPath() -> String {
        AppRuntimeEnvironment.libraryBackupRoot().path
    }

    private static func dataFolderDisplayPath() -> String {
        let folder = URL(fileURLWithPath: dataFolderPath(), isDirectory: true)
        return folder.lastPathComponent
    }
}

/// One path column for both storage rows. Keeping the width and alignment in
/// one component prevents a long data path from pushing the reveal button out
/// of line with the import-source row.
private struct LibraryPathValue: View {
    let display: String
    let fullPath: String

    var body: some View {
        Text(display)
            .font(Typography.captionMono)
            .foregroundStyle(Surface.textSecondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(width: 200, alignment: .trailing)
            .textSelection(.enabled)
            .help(fullPath)
    }
}
