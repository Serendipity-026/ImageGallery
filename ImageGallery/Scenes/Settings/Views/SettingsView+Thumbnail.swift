//
//  SettingsView+Thumbnail.swift
//  ImageGallery
//
//  Viewing settings for thumbnail layout, sizing, labels, badges, and cache.

import Foundation
import SwiftUI

struct ThumbnailSettingsView: View {
    @Bindable var settings: UserSettings

    var body: some View {
        Form {
            SettingsSection(
                title: Copy.settingsThumbnailModeTitle,
                subtitle: Copy.settingsThumbnailModeSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.layoutModeSquareFit,
                    description: nil
                ) {
                    Picker("", selection: $settings.thumbnailLayoutMode) {
                        ForEach(ThumbnailLayoutMode.allCases) { mode in
                            Label(mode.displayName, systemImage: mode.icon).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailModeTitle)
                }
            }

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
                            Text(quality.displayName).tag(quality.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailCacheQualityTitle)
                }
            }
        }
        .formStyle(.grouped)
    }
}
