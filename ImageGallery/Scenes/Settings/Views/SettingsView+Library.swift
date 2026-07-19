//
//  SettingsView+Library.swift
//  ImageGallery
//
//  图库分类设置页。只展示已接入生产导入路径的默认来源文件夹。
//

import os  // Logger.app
import Foundation
import SwiftUI
import UniformTypeIdentifiers  // .folder

// MARK: - 图库
struct LibrarySettingsView: View {
    @Bindable var settings: UserSettings
    @State private var showingImportLocationPanel = false
    @State private var importLocationErrorMessage: String?

    var body: some View {
        Form {
            // 默认导入来源文件夹。托管原图的保存目录由 PhotoStorage 所有。
            SettingsSection(
                title: Copy.settingsLibrarySaveLocationTitle,
                subtitle: Copy.settingsLibrarySaveLocationSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibrarySaveLocationTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Text(currentImportLocationDisplay)
                            .font(Typography.caption)
                            .foregroundStyle(Surface.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 200, alignment: .trailing)
                        Button(Copy.settingsImportLocationChooseButton) {
                            showingImportLocationPanel = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        if settings.importLocationResolvedPath != nil || settings.importLocationBookmark != nil || settings.defaultImportLocation != nil {
                            Button(Copy.settingsImportLocationClearButton) {
                                settings.importLocationBookmark = nil
                                settings.importLocationResolvedPath = nil
                                settings.defaultImportLocation = nil
                            }
                            .buttonStyle(.borderless)
                            .controlSize(.small)
                        }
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
                        Logger.app.error("SecurityScopedBookmark.create 失败: \(String(describing: error), privacy: .public)")
                        importLocationErrorMessage = error.localizedDescription
                    }
                } else if case .failure(let error) = result {
                    if (error as? CocoaError)?.code != .userCancelled {
                        importLocationErrorMessage = error.localizedDescription
                    }
                }
            }
        }
        .formStyle(.grouped)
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
}
