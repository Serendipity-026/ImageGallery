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
        SettingsPane {
            if !isGridMode {
                Label(Copy.settingsGridOnlyNote, systemImage: "info.circle")
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
                    .accessibilityIdentifier("settingsGridOnlyNotice")
            }

            SettingsGroup(title: Copy.settingsGroupThumbnails) {
                SettingsRow(
                    title: Copy.settingsThumbnailRowHeightTitle,
                    description: isGridMode
                        ? Copy.settingsThumbnailRowHeightSubtitle
                        : Copy.settingsGridOnlyNote,
                    showsDivider: true
                ) {
                    Picker("", selection: thumbnailDensity) {
                        ForEach(ThumbnailDensity.allCases) { density in
                            Text("\(density.label) \(Int(density.size))pt").tag(density)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .disabled(!isGridMode)
                    .accessibilityLabel(Copy.settingsThumbnailRowHeightTitle)
                    .accessibilityIdentifier("settingsThumbnailDensityPicker")
                    .accessibilityValue("\(Int(settings.thumbnailSize))pt")
                }

                SettingsRow(
                    title: Copy.settingsThumbnailSpacingTitle,
                    showsDivider: true
                ) {
                    HStack(spacing: Spacing.sm) {
                        Slider(value: $settings.thumbnailSpacing, in: 2...16, step: 1)
                            .frame(width: SettingsLayoutMetrics.sliderWidth)
                            .accessibilityLabel(Copy.settingsThumbnailSpacingTitle)
                            .accessibilityValue("\(Int(settings.thumbnailSpacing))pt")
                            .accessibilityIdentifier("settingsThumbnailSpacingSlider")
                        Text("\(Int(settings.thumbnailSpacing))pt")
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .frame(width: 42, alignment: .trailing)
                    }
                }
                .help(Copy.settingsThumbnailSpacingSubtitle)

                SettingsRow(
                    title: Copy.settingsThumbnailCornerRadiusTitle,
                    showsDivider: false
                ) {
                    HStack(spacing: Spacing.sm) {
                        Slider(value: $settings.thumbnailCornerRadius, in: 0...16, step: 1)
                            .frame(width: SettingsLayoutMetrics.sliderWidth)
                            .accessibilityLabel(Copy.settingsThumbnailCornerRadiusTitle)
                            .accessibilityValue("\(Int(settings.thumbnailCornerRadius))pt")
                            .accessibilityIdentifier("settingsThumbnailCornerRadiusSlider")
                        Text("\(Int(settings.thumbnailCornerRadius))pt")
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .frame(width: 42, alignment: .trailing)
                    }
                }
                .help(Copy.settingsThumbnailCornerRadiusSubtitle)

            }
            .disabled(!isGridMode)

            SettingsGroup(title: Copy.settingsGroupDisplay) {
                SettingsRow(
                    title: Copy.settingsThumbnailShowFilenameTitle,
                    showsDivider: true
                ) {
                    Toggle("", isOn: $settings.showFilename)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailShowFilenameTitle)
                        .accessibilityIdentifier("settingsShowFilenameToggle")
                }
                .help(Copy.settingsThumbnailShowFilenameSubtitle)

                SettingsRow(
                    title: Copy.settingsThumbnailShowFavoriteBadgeTitle,
                    showsDivider: true
                ) {
                    Toggle("", isOn: $settings.showFavoriteBadge)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailShowFavoriteBadgeTitle)
                        .accessibilityIdentifier("settingsShowFavoriteBadgeToggle")
                }
                .help(Copy.settingsThumbnailShowFavoriteBadgeSubtitle)

                SettingsRow(
                    title: Copy.settingsThumbnailCacheQualityTitle,
                    showsDivider: false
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
                        .accessibilityIdentifier("settingsThumbnailCacheQualityPicker")
                }
                .help(Copy.settingsThumbnailCacheQualitySubtitle)
            }
            .disabled(!isGridMode)
        }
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
