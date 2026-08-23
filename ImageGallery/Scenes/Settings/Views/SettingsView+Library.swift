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
    @State private var showingImportLocationPanel = false
    @State private var importLocationErrorMessage: String?

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Copy.settingsGroupFileLocations) {
                SettingsRow(
                    title: Copy.settingsDataLocationTitle,
                    description: Copy.settingsDataLocationSubtitle,
                    showsDivider: true
                ) {
                    Text(Self.dataFolderDisplayPath())
                        .font(Typography.captionMono)
                        .foregroundStyle(Surface.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(width: 174, alignment: .leading)
                        .textSelection(.enabled)
                        .help(Self.dataFolderPath())
                    Button(Copy.settingsShowInFinder) {
                        maintenance.revealDataFolder()
                    }
                    .settingsSecondaryActionStyle()
                    .accessibilityIdentifier("settingsRevealDataFolderButton")
                }

                SettingsRow(
                    title: Copy.settingsLibrarySaveLocationTitle,
                    description: Copy.settingsLibrarySaveLocationSubtitle,
                    showsDivider: false
                ) {
                    Text(currentImportLocationDisplay)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 160, alignment: .leading)
                    Button {
                        showingImportLocationPanel = true
                    } label: {
                        SettingsActionLabel(title: Copy.settingsImportLocationChooseButton)
                    }
                    .settingsPrimaryActionStyle()
                    .accessibilityIdentifier("settingsChooseImportFolderButton")
                    if settings.importLocationResolvedPath != nil || settings.importLocationBookmark != nil || settings.defaultImportLocation != nil {
                        Button(Copy.settingsImportLocationClearButton) {
                            settings.importLocationBookmark = nil
                            settings.importLocationResolvedPath = nil
                            settings.defaultImportLocation = nil
                        }
                        .settingsSecondaryActionStyle()
                        .accessibilityIdentifier("settingsClearImportFolderButton")
                    }
                }
            }

            SettingsGroup(title: Copy.settingsGroupMaintenance) {
                LibraryBackupSettingsSection(
                    maintenance: maintenance
                )
            }

            SettingsGroup(title: Copy.settingsCategoryAdvanced) {
                LibraryDiagnosticsSettingsSection(
                    modelContainer: modelContainer,
                    maintenance: maintenance
                )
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

    private static func dataFolderPath() -> String {
        let fm = FileManager.default
        if let appSupport = try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        ) {
            return appSupport.appendingPathComponent("ImageGallery", isDirectory: true).path
        }
        return NSHomeDirectory()
    }

    private static func dataFolderDisplayPath() -> String {
        let folder = URL(fileURLWithPath: dataFolderPath(), isDirectory: true)
        let parentName = folder.deletingLastPathComponent().lastPathComponent
        guard !parentName.isEmpty else { return folder.lastPathComponent }
        return "\(parentName)/\(folder.lastPathComponent)"
    }

    private static func openDataFolderInFinder() {
        let fm = FileManager.default
        let folder: URL
        if let appSupport = try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) {
            folder = appSupport.appendingPathComponent("ImageGallery", isDirectory: true)
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        } else {
            folder = URL(fileURLWithPath: NSHomeDirectory())
        }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
