//
//  SettingsView+Thumbnail.swift
//  ImageGallery
//
//  Viewing settings for thumbnail layout, sizing, labels, badges, and cache.

import Foundation
import SwiftUI

struct ThumbnailSettingsView: View {
    @Bindable var settings: UserSettings
    let onRequestResetViewing: () -> Void

    var body: some View {
        SettingsPane {
            if !isGridMode {
                // Keep the currently useful viewer preferences at the top of
                // this category. A disabled grid form should not dominate the
                // first screen simply because it appears earlier in the file.
                viewerControls
                SettingsAvailabilityNotice(
                    Copy.settingsGridOnlyNote,
                    accessibilityIdentifier: "settingsGridOnlyNotice"
                )
                thumbnailControls
                displayControls
                advancedControls
            } else {
                thumbnailControls

                displayControls
                advancedControls
                viewerControls
            }

            SettingsGroup(title: Copy.settingsCategoryRecovery) {
                SettingsFooterActionRow(
                    title: Copy.settingsResetViewingLabel,
                    description: Copy.settingsResetViewingDescription
                ) {
                    SettingsActionButton(
                        Copy.settingsResetViewingAction,
                        emphasis: .secondary,
                        action: onRequestResetViewing
                    )
                    .accessibilityIdentifier("settingsResetViewingButton")
                }
            }
        }
    }

    private var thumbnailControls: some View {
        SettingsGroup(title: Copy.settingsGroupThumbnails) {
            SettingsRow(
                title: Copy.settingsThumbnailRowHeightTitle,
                // The page-level notice already explains when grid-only
                // preferences take effect. Keep the row description focused
                // on what this individual control changes.
                description: Copy.settingsThumbnailRowHeightSubtitle
            ) {
                Picker("", selection: thumbnailDensity) {
                    ForEach(ThumbnailDensity.allCases) { density in
                        Text("\(density.label) \(Int(density.size))pt").tag(density)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Copy.settingsThumbnailRowHeightTitle)
                .accessibilityIdentifier("settingsThumbnailDensityPicker")
                .accessibilityValue("\(Int(settings.thumbnailSize))pt")
            }

            thumbnailSliderRow(
                title: Copy.settingsThumbnailSpacingTitle,
                description: Copy.settingsThumbnailSpacingSubtitle,
                value: $settings.thumbnailSpacing,
                range: 2...16,
                accessibilityIdentifier: "settingsThumbnailSpacingSlider"
            )

            thumbnailSliderRow(
                title: Copy.settingsThumbnailCornerRadiusTitle,
                description: Copy.settingsThumbnailCornerRadiusSubtitle,
                value: $settings.thumbnailCornerRadius,
                range: 0...16,
                accessibilityIdentifier: "settingsThumbnailCornerRadiusSlider"
            )
        }
        // These preferences are inert while the library is displayed as a
        // list, but they remain useful to configure in advance. Disabling
        // the entire group forced a needless round trip through General just
        // to prepare the next grid session; the surrounding availability
        // notice makes the deferred effect explicit instead.
    }

    private var displayControls: some View {
        SettingsGroup(title: Copy.settingsGroupDisplay) {
            SettingsRow(
                title: Copy.settingsThumbnailShowFilenameTitle,
                description: Copy.settingsThumbnailShowFilenameSubtitle
            ) {
                Toggle("", isOn: $settings.showFilename)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailShowFilenameTitle)
                    .accessibilityIdentifier("settingsShowFilenameToggle")
            }
            SettingsRow(
                title: Copy.settingsThumbnailShowFavoriteBadgeTitle,
                description: Copy.settingsThumbnailShowFavoriteBadgeSubtitle
            ) {
                Toggle("", isOn: $settings.showFavoriteBadge)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailShowFavoriteBadgeTitle)
                    .accessibilityIdentifier("settingsShowFavoriteBadgeToggle")
            }
        }
        // Filename and badge choices follow the same contract as grid
        // geometry: preserve them as editable preferences even when their
        // visual effect is deferred until the user returns to Grid.
    }

    private var advancedControls: some View {
        SettingsGroup(title: Copy.settingsCategoryAdvancedPerformance) {
            SettingsAdvancedVisibilityRow(isEnabled: $settings.showsAdvancedSettings)

            if settings.showsAdvancedSettings {
                SettingsRow(
                    title: Copy.settingsThumbnailCacheQualityTitle,
                    description: Copy.settingsThumbnailCacheQualitySubtitle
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
            }
        }
    }

    private var viewerControls: some View {
        SettingsGroup(title: String(localized: "viewerSettingsGroup", defaultValue: "大图查看")) {
            SettingsRow(
                title: String(localized: "viewerFilmstripVisibilityTitle", defaultValue: "默认显示胶片带"),
                description: String(localized: "viewerFilmstripVisibilitySubtitle", defaultValue: "可在大图页按 T 随时显示或隐藏")
            ) {
                Toggle("", isOn: $settings.viewerFilmstripVisible)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(String(localized: "viewerFilmstripVisibilityTitle", defaultValue: "默认显示胶片带"))
                    .accessibilityIdentifier("settingsViewerFilmstripVisibleToggle")
            }

            SettingsRow(
                title: String(localized: "viewerStartsFocusedTitle", defaultValue: "进入大图时隐藏侧栏"),
                description: String(localized: "viewerStartsFocusedSubtitle", defaultValue: "优先留出照片画布；仍可通过窗口左上角的侧栏按钮随时显示导航")
            ) {
                Toggle("", isOn: $settings.viewerStartsFocused)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(String(localized: "viewerStartsFocusedTitle", defaultValue: "进入大图时隐藏侧栏"))
                    .accessibilityIdentifier("settingsViewerStartsFocusedToggle")
            }

            SettingsRow(
                title: String(localized: "viewerFilmstripDensityTitle", defaultValue: "胶片带密度"),
                description: String(localized: "viewerFilmstripDensitySubtitle", defaultValue: "按住 Shift 可临时切换到舒展显示")
            ) {
                Picker("", selection: $settings.viewerFilmstripDensity) {
                    ForEach(FilmstripDensity.allCases) { density in
                        Text(density.displayName).tag(density)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: SettingsLayoutMetrics.segmentedControlWidth)
                .accessibilityLabel(String(localized: "viewerFilmstripDensityTitle", defaultValue: "胶片带密度"))
                .accessibilityIdentifier("settingsViewerFilmstripDensityPicker")
            }
        }
    }

    private func thumbnailSliderRow(
        title: String,
        description: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        accessibilityIdentifier: String
    ) -> some View {
        SettingsRow(
            title: title,
            description: description
        ) {
            HStack(spacing: Spacing.sm) {
                Slider(value: value, in: range, step: 1)
                    .frame(width: SettingsLayoutMetrics.sliderWidth)
                    .accessibilityLabel(title)
                    .accessibilityValue("\(Int(value.wrappedValue))pt")
                    .accessibilityIdentifier(accessibilityIdentifier)
                Text("\(Int(value.wrappedValue))pt")
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(width: 42, alignment: .trailing)
            }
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
