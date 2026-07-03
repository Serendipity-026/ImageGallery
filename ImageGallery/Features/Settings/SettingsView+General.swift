//
//  SettingsView+General.swift
//  ImageGallery
//
//  V6.125.1: 抽 GeneralSettingsView (V3.6.13 通用设置) 到独立 file
//    跟 V6.119-124 (ContentViewModel/GridViewModel/ImportViewModel/Settings/ContentView) 范式平行
//    0 业务改动, struct View 抽 file (跟 V6.125 范式 — SettingsView+Panels 都是独立 struct View)
//
//  关联字段:
//    - UserSettings (Settings.swift)
//    - onOpenDataFolder / onResetAll / onShowShortcuts (closure from SettingsView.swift)
//    - Copy (i18n)
//

import Foundation
import SwiftUI

// MARK: - 通用 (启动默认值 + 双击行为 + 高级 actions + V6.90.0: 快捷键)
struct GeneralSettingsView: View {
    @Bindable var settings: UserSettings
    // V6.70: 删 onResetOnboarding 参数 — OnboardingView 取消
    let onOpenDataFolder: () -> Void
    // V6.41: 从 toolbar 移下来 — Reset 跟 destructive actions 同 section
    let onResetAll: () -> Void
    // V6.90.0: 加 onShowShortcuts — 快捷键 row 合并到通用 (原 ShortcutsSettingsView)
    let onShowShortcuts: () -> Void

    var body: some View {
        // V6.42: Photos 风格 — 每个 setting 一个 PhotosSettingRow
        // V6.90.0: 4 个 section — 1) 默认视图模式  2) 默认排序  3) 双击行为  4) 高级 actions (含快捷键入口 + 数据文件夹 + 恢复默认)

        // 默认视图模式
        PhotosSettingRow(
            title: Copy.settingsDefaultViewTitle,
            description: Copy.settingsDefaultViewSubtitle
        ) {
            Picker("", selection: $settings.appViewMode) {
                ForEach(ViewMode.allCases) { mode in
                    Label(mode.label, systemImage: mode.icon).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .accessibilityLabel(Copy.settingsDefaultViewTitle)
        }

        // 默认排序
        PhotosSettingRow(
            title: Copy.settingsDefaultSortTitle,
            description: Copy.settingsDefaultSortSubtitle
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

        // V6.79: 默认缩略图大小 slider 删 — toolbar 集成 slider (Photos 真版 view options 模式)
        //   toolbar 直接改 settings.thumbnailSize (持久化), SettingsView slider 单一入口消除
        //   ThumbnailSizePreview 也删 (slider 已无, preview 跟着无意义)
        //   Copy.settingsThumbnailSizeTitle/Subtitle 等文案保留 (reset 提示仍引用)

        // V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 toggle
        //   关闭 (默认): 系统 toolbar, 跟 V6.85 现状一致
        //   开启: .thickMaterial 玻璃 + 顶部 padding 12pt 留白, 浮岛感 (Photos 真版 floating 近似)
        //   SwiftUI 限制: macOS 无原生 floating capsule API, 用 thickMaterial + padding 模拟
        //   Photos 真版: 浮动 toolbar 圆角 + 玻璃 + 顶部居中 (需 AppKit NSToolbar)
        PhotosSettingRow(
            title: "工具栏浮动模式",
            description: "开启后工具栏使用玻璃材质 + 顶部留白, 视觉上浮在窗口顶部 (类似 Photos.app 浮动模式)"
        ) {
            Toggle("", isOn: $settings.floatingToolbar)
                .toggleStyle(.switch)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("工具栏浮动模式")
        }

        // V6.43: 双击行为 — PhotosSettingRadios 替代 Picker (2 选项, vertical stack 更 Photos)
        PhotosSettingRadios(
            title: Copy.settingsDoubleClickTitle,
            description: Copy.settingsDoubleClickSubtitle,
            options: DoubleClickAction.allCases,
            // V6.216: $settings.doubleClickAction 是 Binding<String>, PhotosSettingRadios 要 Binding<DoubleClickAction>
            //   用 Binding(get:set:) 范式手动 cast — 双向转换 String <-> DoubleClickAction
            selection: Binding(
                get: { DoubleClickAction(rawValue: settings.doubleClickAction) ?? .immersive },
                set: { settings.doubleClickAction = $0.rawValue }
            ),
            label: { $0.displayName },
            optionDescription: { _ in nil }
        )

        // 高级 actions — destructive 操作就地放 (Photos 风格就近)
        //   用 SettingsSection 容器包 3 个 PhotosSettingRow — V6.92.3 视觉统一
        //   之前 1 个 PhotosSettingRow (快捷键) + 2 个 HStack (数据文件夹/重置) 视觉不一致
        //   现在统一 PhotosSettingRow 包装, 整个 section 3 row 同 widget, 视觉锤一致
        SettingsSection(
            title: Copy.settingsAdvancedTitle,
            subtitle: Copy.settingsAdvancedSubtitle
        ) {
            // V6.90.0: 快捷键 row — PhotosSettingRow + 显示 button (替代原 ShortcutsSettingsView)
            //   跟 macOS Sonoma+ System Settings 真版 "Shortcuts" 入口一致
            PhotosSettingRow(
                title: Copy.settingsShortcutsTitle,
                description: Copy.settingsShortcutsSubtitle
            ) {
                Button(Copy.settingsShortcutsShowButton, action: onShowShortcuts)
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
            }
            // V6.92.3: 打开数据文件夹 — HStack 改 PhotosSettingRow (视觉一致)
            //   PhotosSettingRow 提供 title + description + trailing control 跟其他 row 一致
            //   description 为 nil (旧 HStack 只有 label, 没有 description)
            PhotosSettingRow(
                title: Copy.settingsOpenDataFolderLabel,
                description: nil
            ) {
                Button(Copy.settingsOpenDataFolderButton, action: onOpenDataFolder)
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .help(Copy.settingsOpenDataFolderTooltip)  // V6.46: 详细 tooltip
            }
            // V6.92.3: 重置默认 — HStack 改 PhotosSettingRow (视觉一致)
            //   destructive button role 保留 (PhotosSettingRow trailing 接受任何 View)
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
