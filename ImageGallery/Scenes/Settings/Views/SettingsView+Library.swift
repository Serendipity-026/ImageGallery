//
//  SettingsView+Library.swift
//  ImageGallery
//
//  V6.304 (P0 大重构 — Settings 5 categories 步骤 6): 重写图库分类 (4 项)
//  V6.308 (P0 大重构收口): Library 4 项全部改用真字段, 删 V6.304 临时挪用
//  V6.318: 合并旧“导入”分类 — 图库页承载保存位置与导入行为
//   跟 macOS Photos Preferences 风格一致 — 跟功能 1-1 映射
//
//  8 设置项:
//   1) 图库保存位置 (Picker + .fileImporter) — 复用 importLocationBookmark (V6.95.2 既有)
//   2) 导入时复制原图 (Toggle) — settings.copyOnImport (V6.307 真字段, 替 V6.304 autoDeduplicate 临时挪用)
//   3) 保留原始文件路径 (Toggle) — settings.keepOriginalPath (V6.307 真字段, 替 V6.304 autoGenerateThumbnails 临时挪用)
//   4) 检测缺失文件 (Toggle) — settings.detectMissingFiles (V6.307 真字段, 替 V6.304 legacyMigrationFailed 临时挪用)
//   5) 读取 EXIF (Toggle)
//   6) 导入时生成缩略图 (Toggle)
//   7) 跳过重复图片 (Toggle)
//   8) 默认时间来源 (Picker)
//
//  关联字段:
//   - UserSettings (Settings.swift V6.307) — 4 字段 (1 既有 + 3 真字段)
//   - SecurityScopedBookmark — 创建/解析 (V6.95.2 范式)
//   - Copy (Models/UI/Copy+SettingsPage.swift) — 4 row title/subtitle
//

import os  // Logger.app
import Foundation
import SwiftUI
import UniformTypeIdentifiers  // .folder

// MARK: - 图库 (V6.304 重写: 4 设置项, 跟功能 1-1 映射)
struct LibrarySettingsView: View {
    @Bindable var settings: UserSettings
    @State private var showingImportLocationPanel = false

    var body: some View {
        Form {
            // 1) 图库保存位置 (复用 V6.95.2 importLocationBookmark 逻辑)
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
                        Logger.app.error("V6.304 SecurityScopedBookmark.create 失败: \(String(describing: error), privacy: .public)")
                        settings.defaultImportLocation = url.absoluteString
                    }
                }
            }

            // 2) 导入时复制原图 (V6.308: 用真字段 copyOnImport — 替 V6.304 临时挪用 autoDeduplicate)
            SettingsSection(
                title: Copy.settingsLibraryCopyOnImportTitle,
                subtitle: Copy.settingsLibraryCopyOnImportSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryCopyOnImportTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.copyOnImport)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsLibraryCopyOnImportTitle)
                }
            }

            // 3) 保留原始文件路径 (V6.308: 用真字段 keepOriginalPath — 替 V6.304 临时挪用 autoGenerateThumbnails)
            SettingsSection(
                title: Copy.settingsLibraryKeepOriginalPathTitle,
                subtitle: Copy.settingsLibraryKeepOriginalPathSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryKeepOriginalPathTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.keepOriginalPath)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsLibraryKeepOriginalPathTitle)
                }
            }

            // 4) 检测缺失文件 (V6.308: 用真字段 detectMissingFiles — 替 V6.304 临时挪用 legacyMigrationFailed)
            SettingsSection(
                title: Copy.settingsLibraryDetectMissingTitle,
                subtitle: Copy.settingsLibraryDetectMissingSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryDetectMissingTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.detectMissingFiles)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsLibraryDetectMissingTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsImportReadEXIFTitle,
                subtitle: Copy.settingsImportReadEXIFSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsImportReadEXIFTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.readEXIF)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsImportReadEXIFTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsImportAutoGenerateTitle,
                subtitle: Copy.settingsImportAutoGenerateSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsImportAutoGenerateTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.autoGenerateThumbnails)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsImportAutoGenerateTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsImportSkipDuplicatesTitle,
                subtitle: Copy.settingsImportSkipDuplicatesSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsImportSkipDuplicatesTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.autoDeduplicate)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsImportSkipDuplicatesTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsImportTimeSourceTitle,
                subtitle: Copy.settingsImportTimeSourceSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsImportTimeSourceTitle,
                    description: nil
                ) {
                    Picker("", selection: $settings.defaultTimeSource) {
                        ForEach(DefaultTimeSource.allCases) { source in
                            Text(source.displayName).tag(source.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsImportTimeSourceTitle)
                }
            }
        }
        .formStyle(.grouped)
    }

    // V6.95.2 (audit C24): 显示优先级 resolvedPath > 旧 string > 空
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
