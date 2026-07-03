//
//  SettingsView+Library+Language.swift
//  ImageGallery
//
//  V6.125.2: 抽 LibrarySettingsView + LanguageSettingsView 合 1 file
//    跟 V6.119-124 (ContentViewModel/GridViewModel/ImportViewModel/Settings/ContentView) 范式平行
//    0 业务改动, struct View 抽 file (跟 V6.125 范式 — 2 个独立 struct View 合 1 file 减少 file 数量)
//
//  关联字段:
//    - UserSettings (Settings.swift)
//    - Copy (i18n)
//

import os  // V6.169: Logger.app
import Foundation
import SwiftUI
import UniformTypeIdentifiers  // V6.240 A.17 hotfix: .fileImporter L63 用了 UTType.folder, 缺 import


// MARK: - 图库 (导入/导出 + V6.90.0: 回收站)
struct LibrarySettingsView: View {
    @Bindable var settings: UserSettings
    @State private var showingImportLocationPanel = false
    // V6.90.0: 加 onEmptyTrash — 回收站 row 合并到图库 (原 TrashSettingsView 内容)
    let onEmptyTrash: () -> Void

    var body: some View {
        // V6.42: Photos 风格 — 每个 setting 一个 PhotosSettingRow
        // V6.90.0: 5 个 section 用 SettingsSection 容器分组 — section 间间距 16pt (V6.90.6)
        //   1) 默认导入位置  2) 自动去重 + 自动缩略图  3) 导出格式  4) 导出质量  5) 回收站

        // 默认导入位置
        PhotosSettingRow(
            title: Copy.settingsImportLocationTitle,
            description: Copy.settingsImportLocationSubtitle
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
                // V6.95.2 (audit C24): 显示判断优先看 resolvedPath, 再看旧 string
                if settings.importLocationResolvedPath != nil || settings.importLocationBookmark != nil || settings.defaultImportLocation != nil {
                    Button(Copy.settingsImportLocationClearButton) {
                        // V6.95.2: 清掉全部 3 个相关字段 (idempotent, 防不一致)
                        settings.importLocationBookmark = nil
                        settings.importLocationResolvedPath = nil
                        settings.defaultImportLocation = nil
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .fileImporter(
            isPresented: $showingImportLocationPanel,
            allowedContentTypes: [.folder]
        ) { result in
            if case .success(let url) = result {
                // V6.95.2 (audit C24): 沙盒下存 file:// 绝对路径跨 launch 失效
                //   改存 security-scoped bookmark; 旧 defaultImportLocation: String? 字段
                //   保留兜底, 启动时 init() 一次性 read-then-erase 升级
                do {
                    let bookmark = try SecurityScopedBookmark.create(url: url)
                    settings.importLocationBookmark = bookmark
                    settings.importLocationResolvedPath = url.path
                    // V6.95.2: 旧 string 显式清掉 (idempotent, 防不一致)
                    settings.defaultImportLocation = nil
                } catch {
                    // V6.95.2: create 失败 (理论上 .fileImporter 已通过 TCC, 几乎不会失败)
                    //   兜底回旧 string 路径, ImportViewModel 会处理
                    Logger.app.error("V6.95.2 SecurityScopedBookmark.create 失败: \(String(describing: error), privacy: .public)")
                    settings.defaultImportLocation = url.absoluteString
                }
            }
        }

        // V6.43: PhotosCheckbox — 替代 .toggle (switch), 用蓝填充方框 + 白勾
        // V6.58 (audit P1.6): 传 @Binding 直接绑 — 之前传 Bool + onToggle 分离,
        //   外部 mutation (例如 reset()) 不会更新 checkbox 视觉
        PhotosCheckbox(
            title: Copy.settingsImportTitle,
            description: Copy.settingsImportSubtitle,
            isOn: $settings.autoDeduplicate
        )

        PhotosCheckbox(
            title: Copy.settingsAutoThumbnailsLabel,
            description: Copy.settingsAutoGenerateThumbnailsDescription,
            isOn: $settings.autoGenerateThumbnails
        )

        // V6.43: PhotosSettingRadios — 3 个导出格式选项垂直 stacked
        PhotosSettingRadios(
            title: Copy.settingsExportTitle,
            description: Copy.settingsExportSubtitle,
            options: ExportFormat.allCases,
            selection: $settings.appExportFormat,
            label: { $0.displayName },
            optionDescription: { _ in nil }
        )

        // 导出质量 (Slider) — 保留 PhotosSettingRow (slider 复合 row)
        PhotosSettingRow(
            title: Copy.settingsQualityLabel,
            description: nil
        ) {
            HStack(spacing: Spacing.sm) {
                Slider(value: $settings.defaultExportQuality, in: 0.5...1.0, step: 0.05)
                    .frame(width: 160)
                    .accessibilityLabel(Copy.settingsQualityLabel)
                    .accessibilityValue("\(Int(settings.defaultExportQuality * 100))%")
                Text(Copy.exportQualityPercent(Int(settings.defaultExportQuality * 100)))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(width: 40, alignment: .trailing)
            }
        }

        // V6.90.0: 回收站 section 合并 — 原 TrashSettingsView 内容
        //   视觉分组: 直接用 PhotosSettingRadios (跟原 TrashSettingsView 一致),
        //   不用 SettingsSection wrapper (PhotosSettingRadios 自己有 title + description header)
        // V6.43: Photos 真版 radio group — 4 个保留时长选项垂直 stacked
        PhotosSettingRadios(
            title: Copy.settingsRetentionTitle,
            description: Copy.settingsRetentionSubtitle,
            options: TrashRetentionDays.allCases,
            selection: $settings.appTrashRetentionDays,
            label: { $0.displayName },
            optionDescription: { _ in nil }
        )

        // V6.90.0: 清空回收站 action — 单独 PhotosSettingRow (跟 Library 其他 row 一致)
        PhotosSettingRow(
            title: Copy.settingsEmptyTrashTitle,
            description: Copy.settingsEmptyTrashSubtitle
        ) {
            Button(Copy.settingsEmptyTrashButton, role: .destructive, action: onEmptyTrash)
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .help(Copy.settingsEmptyTrashTooltip)  // V6.46: 详细 tooltip
        }
    }

    // V6.95.2 (audit C24): 显示优先级 resolvedPath > 旧 string > 空
    //   resolvedPath 是启动时 bookmark resolve 出的 path, 沙盒下稳定
    //   旧 string 仅在 V6.95.2 升级期/异常路径出现, fallback 兜底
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

// MARK: - V6.39.0 NEW: 语言 (独立 category)
struct LanguageSettingsView: View {
    @Bindable var settings: UserSettings

    var body: some View {
        // V6.42: Photos 风格 row
        PhotosSettingRow(
            title: Copy.settingsLanguageTitle,
            description: Copy.settingsLanguageSubtitle
        ) {
            // V6.235 A.12 hotfix: UserSettings 真属性是 language: String (V6.131 P1-1),
            //   Picker binding 要 $settings.language (String), tag 要 lang.rawValue 配对
            Picker("", selection: $settings.language) {
                ForEach(Language.allCases) { lang in
                    Text(lang.displayName).tag(lang.rawValue)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        }
    }
}
