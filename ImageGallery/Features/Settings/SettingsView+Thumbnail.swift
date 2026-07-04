//
//  SettingsView+Thumbnail.swift
//  ImageGallery
//
//  V6.301 (P0 大重构 — Settings 5 categories 步骤 3): 缩略图分类 8 设置项
//   跟 macOS Photos Preferences 风格一致 — 重点实现, V6.305 接线到 PhotoGridView
//
//  8 设置项:
//   1) 缩略图模式 (Picker) — 已有 thumbnailLayoutMode
//   2) 默认行高 (Slider) — 已有 thumbnailSize
//   3) 图片间距 (Slider) — 新加 thumbnailSpacing (V6.299)
//   4) 缩略图圆角 (Slider) — 新加 thumbnailCornerRadius (V6.299)
//   5) 显示文件名 (Toggle) — 新加 showFilename (V6.299)
//   6) 显示收藏角标 (Toggle) — 新加 showFavoriteBadge (V6.299)
//   7) 异步缩略图缓存 (Toggle) — 新加 asyncThumbnailCache (V6.299)
//   8) 缩略图缓存质量 (Picker) — 新加 thumbnailCacheQuality (V6.299)
//
//  关联字段:
//   - UserSettings (Settings.swift V6.299) — 8 字段
//   - ThumbnailLayoutMode / ThumbnailCacheQuality (Models/ViewModel/Settings) — 2 enum
//   - Copy (Models/UI/Copy+SettingsPage.swift V6.299) — 8 category title/subtitle + 3 cache quality label
//

import Foundation
import SwiftUI

// MARK: - V6.301: 缩略图分类 (8 设置项, macOS Photos Preferences 风格)
struct ThumbnailSettingsView: View {
    @Bindable var settings: UserSettings

    var body: some View {
        // V6.92.2: VStack spacing Spacing.lg (16pt) — section 间 16pt 视觉分组
        VStack(alignment: .leading, spacing: Spacing.lg) {
            // 1) 缩略图模式 (跟 V6.79 既有 thumbnailLayoutMode 字段)
            SettingsSection(
                title: Copy.settingsThumbnailModeTitle,
                subtitle: Copy.settingsThumbnailModeSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.layoutModeSquareFit,  // 复用 V6.12.13 命名 (显示"网格")
                    description: nil
                ) {
                    Picker("", selection: $settings.thumbnailLayoutMode) {
                        ForEach(ThumbnailLayoutMode.allCases) { mode in
                            Label(mode.displayName, systemImage: mode.icon).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailModeTitle)
                }
            }

            // 2) 默认行高 slider (跟 V6.79 既有 thumbnailSize 字段, 100-260 范围)
            SettingsSection(
                title: Copy.settingsThumbnailRowHeightTitle,
                subtitle: Copy.settingsThumbnailRowHeightSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailRowHeightTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Slider(value: $settings.thumbnailSize, in: 100...260, step: 10)
                            .frame(width: 200)
                            .accessibilityLabel(Copy.settingsThumbnailRowHeightTitle)
                            .accessibilityValue("\(Int(settings.thumbnailSize))pt")
                        Text("\(Int(settings.thumbnailSize))pt")
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .frame(width: 50, alignment: .trailing)
                    }
                }
            }

            // 3) 图片间距 (V6.299 thumbnailSpacing)
            SettingsSection(
                title: Copy.settingsThumbnailSpacingTitle,
                subtitle: Copy.settingsThumbnailSpacingSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailSpacingTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Slider(value: $settings.thumbnailSpacing, in: 2...16, step: 1)
                            .frame(width: 200)
                            .accessibilityLabel(Copy.settingsThumbnailSpacingTitle)
                            .accessibilityValue("\(Int(settings.thumbnailSpacing))pt")
                        Text("\(Int(settings.thumbnailSpacing))pt")
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .frame(width: 50, alignment: .trailing)
                    }
                }
            }

            // 4) 缩略图圆角 (V6.299 thumbnailCornerRadius)
            SettingsSection(
                title: Copy.settingsThumbnailCornerRadiusTitle,
                subtitle: Copy.settingsThumbnailCornerRadiusSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailCornerRadiusTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Slider(value: $settings.thumbnailCornerRadius, in: 0...16, step: 1)
                            .frame(width: 200)
                            .accessibilityLabel(Copy.settingsThumbnailCornerRadiusTitle)
                            .accessibilityValue("\(Int(settings.thumbnailCornerRadius))pt")
                        Text("\(Int(settings.thumbnailCornerRadius))pt")
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .frame(width: 50, alignment: .trailing)
                    }
                }
            }

            // 5) 显示文件名 (V6.299 showFilename)
            SettingsSection(
                title: Copy.settingsThumbnailShowFilenameTitle,
                subtitle: Copy.settingsThumbnailShowFilenameSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailShowFilenameTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.showFilename)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailShowFilenameTitle)
                }
            }

            // 6) 显示收藏角标 (V6.299 showFavoriteBadge)
            SettingsSection(
                title: Copy.settingsThumbnailShowFavoriteBadgeTitle,
                subtitle: Copy.settingsThumbnailShowFavoriteBadgeSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailShowFavoriteBadgeTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.showFavoriteBadge)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailShowFavoriteBadgeTitle)
                }
            }

            // 7) 异步缩略图缓存 (V6.299 asyncThumbnailCache)
            SettingsSection(
                title: Copy.settingsThumbnailAsyncCacheTitle,
                subtitle: Copy.settingsThumbnailAsyncCacheSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailAsyncCacheTitle,
                    description: nil
                ) {
                    Toggle("", isOn: $settings.asyncThumbnailCache)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailAsyncCacheTitle)
                }
            }

            // 8) 缩略图缓存质量 (V6.299 thumbnailCacheQuality 3 档)
            SettingsSection(
                title: Copy.settingsThumbnailCacheQualityTitle,
                subtitle: Copy.settingsThumbnailCacheQualitySubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailCacheQualityTitle,
                    description: nil
                ) {
                    Picker("", selection: $settings.thumbnailCacheQuality) {
                        ForEach(ThumbnailCacheQuality.allCases) { quality in
                            Text(quality.displayName).tag(quality)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailCacheQualityTitle)
                }
            }
        }
    }
}
