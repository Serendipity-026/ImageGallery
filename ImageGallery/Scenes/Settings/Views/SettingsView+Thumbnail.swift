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
        SettingsPane(title: SettingsCategory.viewing.title) {
            thumbnailControls
            displayControls
            advancedControls
            viewerControls

            SettingsSection(Copy.Settings.settingsCategoryRecovery, recovery: true) {
                SettingsRow(
                    title: Copy.Feedback.settingsResetViewingLabel,
                    description: Copy.Feedback.settingsResetViewingDescription
                ) {
                    FormActionButton(
                        Copy.Feedback.settingsResetViewingAction,
                        emphasis: .secondary,
                        action: onRequestResetViewing
                    )
                    .accessibilityIdentifier("settingsResetViewingButton")
                }
            }
        }
    }

    private var thumbnailControls: some View {
        SettingsSection {
            SettingsRow(
                title: Copy.Settings.settingsThumbnailRowHeightTitle,
                // The page-level notice already explains when grid-only
                // preferences take effect. Keep the row description focused
                // on what this individual control changes.
                description: Copy.Settings.settingsThumbnailRowHeightSubtitle,
                showsDivider: true
            ) {
                Picker("", selection: thumbnailDensity) {
                    ForEach(ThumbnailDensity.allCases) { density in
                        Text(density.label).tag(density)
                    }
                }
                .settingsMenuPickerStyle()
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Copy.Settings.settingsThumbnailRowHeightTitle)
                .accessibilityIdentifier("settingsThumbnailDensityPicker")
                .accessibilityValue("\(Int(settings.thumbnailSize))pt")
            }

            thumbnailSliderRow(
                title: Copy.Settings.settingsThumbnailSpacingTitle,
                description: Copy.Settings.settingsThumbnailSpacingSubtitle,
                value: $settings.thumbnailSpacing,
                range: 2...16,
                showsDivider: true,
                accessibilityIdentifier: "settingsThumbnailSpacingSlider"
            )

            thumbnailSliderRow(
                title: Copy.Settings.settingsThumbnailCornerRadiusTitle,
                description: Copy.Settings.settingsThumbnailCornerRadiusSubtitle,
                value: $settings.thumbnailCornerRadius,
                range: 0...16,
                accessibilityIdentifier: "settingsThumbnailCornerRadiusSlider"
            )
        } header: {
            Text(Copy.Settings.settingsGroupThumbnails)
        } footer: {
            if !isGridMode {
                SettingsAvailabilityNotice(
                    Copy.Settings.settingsGridOnlyNote,
                    accessibilityIdentifier: "settingsGridOnlyNotice"
                )
            }
        }
        // These preferences are inert while the library is displayed as a
        // list, but they remain useful to configure in advance. Disabling
        // the entire group forced a needless round trip through General just
        // to prepare the next grid session; the surrounding availability
        // notice makes the deferred effect explicit instead.
    }

    private var displayControls: some View {
        SettingsSection(Copy.Settings.settingsGroupDisplay) {
            SettingsRow(
                title: Copy.Settings.settingsThumbnailShowFilenameTitle,
                description: Copy.Settings.settingsThumbnailShowFilenameSubtitle,
                showsDivider: true
            ) {
                Toggle("", isOn: $settings.showFilename)
                    .settingsSwitch(Copy.Settings.settingsThumbnailShowFilenameTitle)
                    .accessibilityIdentifier("settingsShowFilenameToggle")
            }

            SettingsRow(
                title: Copy.Settings.settingsThumbnailShowKindBadgesTitle,
                description: Copy.Settings.settingsThumbnailShowKindBadgesSubtitle,
                showsDivider: settings.showKindBadges
            ) {
                Toggle("", isOn: $settings.showKindBadges)
                    .settingsSwitch(Copy.Settings.settingsThumbnailShowKindBadgesTitle)
                    .accessibilityIdentifier("settingsShowKindBadgesToggle")
            }

            if settings.showKindBadges {
                SettingsRow(
                    title: Copy.Settings.settingsThumbnailShowImageKindBadgesTitle
                ) {
                    Toggle("", isOn: $settings.showImageKindBadges)
                        .settingsSwitch(Copy.Settings.settingsThumbnailShowImageKindBadgesTitle)
                        .help(Copy.Settings.settingsThumbnailShowImageKindBadgesSubtitle)
                        .accessibilityIdentifier("settingsShowImageKindBadgesToggle")
                }
            }
        }
        // Filename and badge choices follow the same contract as grid
        // geometry: preserve them as editable preferences even when their
        // visual effect is deferred until the user returns to Grid.
    }

    @ViewBuilder
    private var advancedControls: some View {
        if settings.showsAdvancedSettings {
            SettingsSection(Copy.Settings.settingsCategoryAdvanced) {
                SettingsRow(
                    title: Copy.Settings.settingsThumbnailCacheQualityTitle,
                    description: Copy.Settings.settingsThumbnailCacheQualitySubtitle
                ) {
                    Picker("", selection: $settings.thumbnailCacheQuality) {
                        ForEach(ThumbnailCacheQuality.allCases) { quality in
                            Text(quality.displayName).tag(quality.rawValue)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.Settings.settingsThumbnailCacheQualityTitle)
                    .accessibilityIdentifier("settingsThumbnailCacheQualityPicker")
                }
            }
        }
    }

    private var viewerControls: some View {
        SettingsSection(Copy.Settings.settingsViewerSettingsGroup) {
            if PhotoViewerFilmstripAvailability.isEnabled {
                SettingsRow(
                    title: Copy.Settings.settingsViewerFilmstripVisibilityTitle,
                    description: Copy.Settings.settingsViewerFilmstripVisibilitySubtitle,
                    showsDivider: true
                ) {
                    Toggle("", isOn: $settings.viewerFilmstripVisible)
                        .settingsSwitch(Copy.Settings.settingsViewerFilmstripVisibilityTitle)
                        .accessibilityIdentifier("settingsViewerFilmstripVisibleToggle")
                }
            }

            SettingsRow(
                title: Copy.Settings.settingsViewerStartsFocusedTitle,
                description: Copy.Settings.settingsViewerStartsFocusedSubtitle,
                showsDivider: true
            ) {
                Toggle("", isOn: $settings.viewerStartsFocused)
                    .settingsSwitch(Copy.Settings.settingsViewerStartsFocusedTitle)
                    .accessibilityIdentifier("settingsViewerStartsFocusedToggle")
            }

            if PhotoViewerFilmstripAvailability.isEnabled {
                SettingsRow(
                    title: Copy.Settings.settingsViewerFilmstripDensityTitle,
                    description: Copy.Settings.settingsViewerFilmstripDensitySubtitle,
                    showsDivider: true
                ) {
                    SettingsSegmentedControl(
                        options: FilmstripDensity.allCases,
                        selection: $settings.viewerFilmstripDensity,
                        label: { $0.displayName },
                        accessibilityLabel: Copy.Settings.settingsViewerFilmstripDensityTitle,
                        accessibilityIdentifier: "settingsViewerFilmstripDensityPicker",
                        totalWidth: 168
                    )
                }
            }

            SettingsRow(
                title: Copy.Settings.settingsSlideshowIntervalTitle,
                description: Copy.Settings.settingsSlideshowIntervalSubtitle
            ) {
                Picker("", selection: $settings.slideshowInterval) {
                    ForEach(SlideshowInterval.allCases) { interval in
                        Text(interval.label).tag(interval)
                    }
                }
                .settingsMenuPickerStyle()
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Copy.Settings.settingsSlideshowIntervalTitle)
                .accessibilityIdentifier("settingsSlideshowIntervalPicker")
            }
        }
    }

    private func thumbnailSliderRow(
        title: String,
        description: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        showsDivider: Bool = false,
        accessibilityIdentifier: String
    ) -> some View {
        SettingsRow(
            title: title,
            description: description,
            showsDivider: showsDivider
        ) {
            ChromeSlider(
                value: value,
                range: range,
                step: 1,
                width: 148,
                accessibilityLabel: title,
                accessibilityValue: "\(Int(value.wrappedValue))pt",
                accessibilityIdentifier: accessibilityIdentifier
            )
            Text("\(Int(value.wrappedValue)) pt")
                .monospacedDigit()
                .frame(width: 50, alignment: .trailing)
                .accessibilityHidden(true)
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
