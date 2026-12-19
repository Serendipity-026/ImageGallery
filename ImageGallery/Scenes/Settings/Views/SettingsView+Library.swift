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
                    location: (Self.dataFolderPath(), "settingsDataPath"),
                    showsDivider: true
                ) {
                    FormActionButton(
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
                    location: (currentImportLocation, "settingsImportPath")
                ) {
                    FormActionButton(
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
                        FormActionButton(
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

            SettingsSection(Copy.settingsCategoryRecovery, recovery: true) {
                SettingsRow(
                    title: Copy.settingsResetLibraryLabel,
                    description: Copy.settingsResetLibraryDescription,
                    showsDivider: true
                ) {
                    FormActionButton(
                        Copy.settingsResetLibraryAction,
                        emphasis: .secondary,
                        action: onRequestResetLibrary
                    )
                    .accessibilityIdentifier("settingsResetLibraryButton")
                }
                LibraryRestoreSettingsRow(maintenance: maintenance)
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
        .sheet(isPresented: Binding(
                get: { importLocationErrorMessage != nil },
                set: { if !$0 { importLocationErrorMessage = nil } }
            )) {
            AppInformationDialog(title: Copy.importLocationMissingTitle,
                                 message: importLocationErrorMessage ?? Copy.importLocationMissingMessage)
        }
    }

    // 显示优先级: resolvedPath > 旧 string > 空
    private var currentImportLocation: String? {
        if let resolved = settings.importLocationResolvedPath, !resolved.isEmpty {
            return resolved
        }
        if let urlString = settings.defaultImportLocation,
           let url = URL(string: urlString) {
            return url.path
        }
        return nil
    }

    private static func dataFolderPath() -> String {
        AppRuntimeEnvironment.libraryBackupRoot().path
    }
}
