//
//  SettingsView+Import.swift
//  ImageGallery
//
//  V6.302 (P0 大重构 — Settings 5 categories 步骤 4): 导入分类 4 设置项
//   跟 import 流程配对 — 4 row 简洁, 跟 macOS Photos Import 风格一致
//
//  4 设置项:
//   1) 读取 EXIF (Toggle) — 新加 readEXIF (V6.299)
//   2) 导入时生成缩略图 (Toggle) — 复用 autoGenerateThumbnails (V5.90)
//   3) 跳过重复图片 (Toggle) — 复用 autoDeduplicate (V5.90)
//   4) 默认时间来源 (Picker) — 新加 defaultTimeSource 3 档 (V6.299)
//
//  关联字段:
//   - UserSettings (Settings.swift V6.299) — 4 字段 (2 新 + 2 既有)
//   - DefaultTimeSource (Models/ViewModel/Settings/DefaultTimeSource.swift V6.299) — 3 档 enum
//   - Copy (Models/UI/Copy+SettingsPage.swift V6.299) — 4 title/subtitle + 3 time source label
//

import Foundation
import SwiftUI

// MARK: - V6.302: 导入分类 (4 设置项, 跟 import 流程配对)
struct ImportSettingsView: View {
    @Bindable var settings: UserSettings

    var body: some View {
        // V6.92.2: VStack spacing Spacing.lg (16pt) — section 间 16pt 视觉分组
        VStack(alignment: .leading, spacing: Spacing.lg) {
            // 1) 读取 EXIF (V6.299 readEXIF, 默认 true)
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

            // 2) 导入时生成缩略图 (复用 V5.90 autoGenerateThumbnails)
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

            // 3) 跳过重复图片 (复用 V5.90 autoDeduplicate)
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

            // 4) 默认时间来源 (V6.299 defaultTimeSource, 3 档 enum)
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
                            Text(source.displayName).tag(source)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsImportTimeSourceTitle)
                }
            }
        }
    }
}
