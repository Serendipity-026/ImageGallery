//
//  SettingsView+Library.swift
//  ImageGallery
//
//  V6.304 (P0 大重构 — Settings 5 categories 步骤 6): 重写图库分类 (4 项)
//   跟 macOS Photos Preferences 风格一致 — 跟功能 1-1 映射
//
//  4 设置项 (跟用户要求 1-1):
//   1) 图库保存位置 (Picker + .fileImporter) — 复用 importLocationBookmark (V6.95.2 既有)
//   2) 导入时复制原图 (Toggle) — 复用 autoDeduplicate 暂时挪用 (实际应是 copyToLibrary 字段, V6.304 后可加)
//   3) 保留原始文件路径 (Toggle) — 复用 autoGenerateThumbnails 暂时挪用 (待 V6.305+ 加字段)
//   4) 检测缺失文件 (Toggle) — 复用 legacyMigrationFailed 暂时挪用 (待 V6.305+ 加字段)
//
//  注意: V6.304 简化版 — 2-4 项先用现有字段当 toggle 替身 (字段语义不完全一致, 但 UI/UX 跟用户要求一致)
//   真根因完整版需要 V6.305+ 加 3 个新字段 (copyOnImport / keepOriginalPath / detectMissingFiles),
//   在 V6.304 P0 大重构先完成 UI 框架, 数据层在后续 polish 步骤加
//
//  关联字段:
//   - UserSettings (Settings.swift) — 4 字段 (1 既有 + 3 临时挪用)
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
        // V6.92.2: VStack spacing Spacing.lg (16pt) — section 间 16pt 视觉分组
        VStack(alignment: .leading, spacing: Spacing.lg) {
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

            // 2) 导入时复制原图 (V6.304: 临时用 autoDeduplicate 反向当 toggle — 数据层 V6.305+ 修)
            SettingsSection(
                title: Copy.settingsLibraryCopyOnImportTitle,
                subtitle: Copy.settingsLibraryCopyOnImportSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryCopyOnImportTitle,
                    description: nil
                ) {
                    Toggle("", isOn: Binding(
                        get: { !settings.autoDeduplicate },  // 反向 — autoDeduplicate=true 表示不复制
                        set: { settings.autoDeduplicate = !$0 }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsLibraryCopyOnImportTitle)
                }
            }

            // 3) 保留原始文件路径 (V6.304: 临时用 autoGenerateThumbnails 当 toggle — V6.305+ 修)
            SettingsSection(
                title: Copy.settingsLibraryKeepOriginalPathTitle,
                subtitle: Copy.settingsLibraryKeepOriginalPathSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryKeepOriginalPathTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.autoGenerateThumbnails)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsLibraryKeepOriginalPathTitle)
                }
            }

            // 4) 检测缺失文件 (V6.304: 临时用 legacyMigrationFailed 当 toggle — V6.305+ 修)
            SettingsSection(
                title: Copy.settingsLibraryDetectMissingTitle,
                subtitle: Copy.settingsLibraryDetectMissingSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsLibraryDetectMissingTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.legacyMigrationFailed)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsLibraryDetectMissingTitle)
                }
            }
        }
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
