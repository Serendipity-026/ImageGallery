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
                    title: Copy.settingsThumbnailModeTitle,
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
                    .accessibilityLabel(Copy.settingsThumbnailModeTitle)
                }
            }

            if !isGridMode {
                Text(Copy.settingsGridOnlyNote)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
            }

            Group {
            SettingsSection(
                title: Copy.settingsThumbnailRowHeightTitle,
                subtitle: Copy.settingsThumbnailRowHeightSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsThumbnailRowHeightTitle,
                    description: nil
                ) {
                    Picker("", selection: thumbnailDensity) {
                        ForEach(ThumbnailDensity.allCases) { density in
                            Text("\(density.label) \(Int(density.size))pt").tag(density)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: SettingsLayoutMetrics.segmentedControlWidth)
                    .labelsHidden()
                    .accessibilityLabel(Copy.settingsThumbnailRowHeightTitle)
                    .accessibilityValue("\(Int(settings.thumbnailSize))pt")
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
                            .frame(width: SettingsLayoutMetrics.sliderWidth)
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
                            .frame(width: SettingsLayoutMetrics.sliderWidth)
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
            .disabled(!isGridMode)
        }
        .formStyle(.grouped)
    }

    private var isGridMode: Bool {
        SettingsControlAvailability.gridThumbnailControlsEnabled(for: settings.appViewMode)
    }

    private var thumbnailDensity: Binding<ThumbnailDensity> {
        Binding(
            get: { ThumbnailDensity.nearest(to: CGFloat(settings.thumbnailSize)) },
            set: { settings.thumbnailSize = Double($0.size) }
        )
    }
}
