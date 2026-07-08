//
//  SettingsView+General.swift
//  ImageGallery
//
//  V6.304 (P0 大重构 — Settings 5 categories 步骤 6): 简化通用分类
//   跟 macOS Photos Preferences 风格一致 — 启动默认值 + 默认排序 + 数据位置 + 重置
//
//  精简项:
//   1) 启动时默认视图 (Picker) — 复用 ViewMode (V3.6.13 既有)
//   2) 默认排序 (Picker) — 复用 SortOption (V3.6.13 既有)
//   3) 数据文件夹位置
//   4) 恢复默认
//
//  删 3 旧项 (V6.300 重构后并到其它分类):
//   - 工具栏浮动模式 toggle — 移到 Appearance (但 V6.304 删整个 Appearance 分类, 跟 reset 一起砍)
//   - 快捷键 row — V6.90.0 走 Help menu (KeyboardShortcutsSheet 走 menu), 不在 settings
//   - 高级 actions section (快捷键 + 数据文件夹 + 重置) — 重置并到 General 末, 数据文件夹/快捷键从设置删
//
//  关联字段:
//   - UserSettings (Settings.swift) — viewModeRaw / sortOption
//   - ViewMode (Models/ViewModel/State) — 4 case enum
//   - SortOption (Models/ViewModel/State) — 多 case enum
//   - Copy (Models/UI/Copy+SettingsPage.swift) — 各 row title/subtitle
//

import Foundation
import SwiftUI
import AppKit  // V6.P6.3: NSWorkspace + FileManager 显示数据文件夹

// MARK: - 通用 (启动默认值 + 默认排序 + 数据位置 + 恢复默认)
struct GeneralSettingsView: View {
    @Bindable var settings: UserSettings
    // V6.304: 重置并到通用末 — 跟 reset 配对
    let onResetAll: () -> Void

    var body: some View {
        Form {
            // 1) 启动时默认视图
            SettingsSection(
                title: Copy.settingsDefaultStartupViewTitle,
                subtitle: Copy.settingsDefaultStartupViewSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDefaultStartupViewTitle,
                    description: nil
                ) {
                    Picker("", selection: $settings.appViewMode) {
                        ForEach(ViewMode.allCases) { mode in
                            Label(mode.label, systemImage: mode.icon).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsDefaultStartupViewTitle)
                }
            }

            // 2) 默认排序
            SettingsSection(
                title: Copy.settingsDefaultSortTitle,
                subtitle: Copy.settingsDefaultSortSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDefaultSortTitle,
                    description: nil
                ) {
                    Picker("", selection: $settings.sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.label).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsDefaultSortTitle)
                }
            }

            // V6.P6.3 (Phase 6 settings 打磨, 2026-07-07): 数据文件夹 — 显示 Application Support/ImageGallery/ 路径 + "在 Finder 中显示"
            //   范式: macOS Sonoma+ Photos 真版 Settings > General > Library Location 显示完整路径 + reveal button
            //   视觉: row 显示 path (captionMono, secondary) + "在 Finder 中显示" button (.bordered)
            //   路径走 Application Support directory, 自动 resolve — 不需要 settings 字段
            SettingsSection(
                title: Copy.settingsDataLocationTitle,
                subtitle: Copy.settingsDataLocationSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDataLocationTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Text(Self.dataFolderPath())
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 280, alignment: .leading)
                            .textSelection(.enabled)
                        Button(Copy.settingsShowInFinder) {
                            Self.openDataFolderInFinder()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            // 4) 恢复默认 (destructive action 就近放, 跟 macOS Photos Preferences 风格)
            SettingsSection(
                title: Copy.settingsResetAllLabel,
                subtitle: nil
            ) {
                PhotosSettingRow(
                    title: Copy.settingsResetAllLabel,
                    description: nil
                ) {
                    Button(Copy.settingsResetAll, role: .destructive, action: onResetAll)
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                }
            }
        }
        .formStyle(.grouped)
    }

    // V6.P6.3: 解析 Application Support/ImageGallery 路径 (跟 ContentView.swift 现有路径约定一致)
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

    // V6.P6.3: 在 Finder 中显示数据文件夹 — 路径不存在时创建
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
