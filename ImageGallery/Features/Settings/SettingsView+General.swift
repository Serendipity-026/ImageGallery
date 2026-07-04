//
//  SettingsView+General.swift
//  ImageGallery
//
//  V6.304 (P0 大重构 — Settings 5 categories 步骤 6): 简化通用分类 (3 row 精简)
//   跟 macOS Photos Preferences 风格一致 — 启动默认值 + 双击行为 + 重置
//
//  3 精简项:
//   1) 启动时默认视图 (Picker) — 复用 ViewMode (V3.6.13 既有)
//   2) 默认排序 (Picker) — 复用 SortOption (V3.6.13 既有)
//   3) 双击行为 (PhotosSettingRadios) — 复用 DoubleClickAction (V6.39.0 既有)
//
//  删 3 旧项 (V6.300 重构后并到其它分类):
//   - 工具栏浮动模式 toggle — 移到 Appearance (但 V6.304 删整个 Appearance 分类, 跟 reset 一起砍)
//   - 快捷键 row — V6.90.0 走 Help menu (KeyboardShortcutsSheet 走 menu), 不在 settings
//   - 高级 actions section (快捷键 + 数据文件夹 + 重置) — 重置并到 General 末, 数据文件夹/快捷键从设置删
//
//  关联字段:
//   - UserSettings (Settings.swift) — 3 字段 (viewModeRaw / sortOption / doubleClickAction)
//   - ViewMode (Models/ViewModel/State) — 4 case enum
//   - SortOption (Models/ViewModel/State) — 多 case enum
//   - DoubleClickAction (Models/UI) — 2 case enum
//   - Copy (Models/UI/Copy+SettingsPage.swift) — 各 row title/subtitle
//

import Foundation
import SwiftUI

// MARK: - 通用 (启动默认值 + 双击行为 + 恢复默认)
struct GeneralSettingsView: View {
    @Bindable var settings: UserSettings
    // V6.304: 重置并到通用末 — 跟 reset 配对
    let onResetAll: () -> Void

    var body: some View {
        // V6.92.2: VStack spacing Spacing.lg (16pt) — section 间 16pt 视觉分组
        VStack(alignment: .leading, spacing: Spacing.lg) {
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

            // 3) 双击行为
            SettingsSection(
                title: Copy.settingsDoubleClickTitle,
                subtitle: Copy.settingsDoubleClickSubtitle
            ) {
                PhotosSettingRadios(
                    title: Copy.settingsDoubleClickTitle,
                    description: nil,
                    options: DoubleClickAction.allCases,
                    selection: Binding(
                        get: { DoubleClickAction(rawValue: settings.doubleClickAction) ?? .immersive },
                        set: { settings.doubleClickAction = $0.rawValue }
                    ),
                    label: { $0.displayName },
                    optionDescription: { _ in nil }
                )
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
    }
}
