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

            SettingsSection(Copy.settingsCategoryRecovery, recovery: true) {
                SettingsRow(
                    title: Copy.settingsResetViewingLabel,
                    description: Copy.settingsResetViewingDescription
                ) {
                    FormActionButton(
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
        SettingsSection {
            SettingsRow(
                title: Copy.settingsThumbnailRowHeightTitle,
                // The page-level notice already explains when grid-only
                // preferences take effect. Keep the row description focused
                // on what this individual control changes.
                description: Copy.settingsThumbnailRowHeightSubtitle,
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
                .accessibilityLabel(Copy.settingsThumbnailRowHeightTitle)
                .accessibilityIdentifier("settingsThumbnailDensityPicker")
                .accessibilityValue("\(Int(settings.thumbnailSize))pt")
            }

            thumbnailSliderRow(
                title: Copy.settingsThumbnailSpacingTitle,
                description: Copy.settingsThumbnailSpacingSubtitle,
                value: $settings.thumbnailSpacing,
                range: 2...16,
                showsDivider: true,
                accessibilityIdentifier: "settingsThumbnailSpacingSlider"
            )

            thumbnailSliderRow(
                title: Copy.settingsThumbnailCornerRadiusTitle,
                description: Copy.settingsThumbnailCornerRadiusSubtitle,
                value: $settings.thumbnailCornerRadius,
                range: 0...16,
                accessibilityIdentifier: "settingsThumbnailCornerRadiusSlider"
            )
        } header: {
            Text(Copy.settingsGroupThumbnails)
        } footer: {
            if !isGridMode {
                SettingsAvailabilityNotice(
                    Copy.settingsGridOnlyNote,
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
        SettingsSection(Copy.settingsGroupDisplay) {
            SettingsRow(
                title: Copy.settingsThumbnailShowFilenameTitle,
                description: Copy.settingsThumbnailShowFilenameSubtitle,
                showsDivider: true
            ) {
                Toggle("", isOn: $settings.showFilename)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailShowFilenameTitle)
                    .accessibilityIdentifier("settingsShowFilenameToggle")
            }

            SettingsRow(
                title: Copy.settingsThumbnailShowKindBadgesTitle,
                description: Copy.settingsThumbnailShowKindBadgesSubtitle,
                showsDivider: settings.showKindBadges
            ) {
                Toggle("", isOn: $settings.showKindBadges)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailShowKindBadgesTitle)
                    .accessibilityIdentifier("settingsShowKindBadgesToggle")
            }

            if settings.showKindBadges {
                SettingsRow(
                    title: Copy.settingsThumbnailShowImageKindBadgesTitle,
                    description: Copy.settingsThumbnailShowImageKindBadgesSubtitle
                ) {
                    Toggle("", isOn: $settings.showImageKindBadges)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsThumbnailShowImageKindBadgesTitle)
                        .accessibilityIdentifier("settingsShowImageKindBadgesToggle")
                }
            }
        }
        // Filename and badge choices follow the same contract as grid
        // geometry: preserve them as editable preferences even when their
        // visual effect is deferred until the user returns to Grid.
    }

    private var advancedControls: some View {
        SettingsSection(Copy.settingsCategoryAdvanced) {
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
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsThumbnailCacheQualityTitle)
                    .accessibilityIdentifier("settingsThumbnailCacheQualityPicker")
                }
            }
        }
    }

    private var viewerControls: some View {
        SettingsSection(Copy.settingsViewerSettingsGroup) {
            if PhotoViewerFilmstripAvailability.isEnabled {
                SettingsRow(
                    title: Copy.settingsViewerFilmstripVisibilityTitle,
                    description: Copy.settingsViewerFilmstripVisibilitySubtitle,
                    showsDivider: true
                ) {
                    Toggle("", isOn: $settings.viewerFilmstripVisible)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel(Copy.settingsViewerFilmstripVisibilityTitle)
                        .accessibilityIdentifier("settingsViewerFilmstripVisibleToggle")
                }
            }

            SettingsRow(
                title: Copy.settingsViewerStartsFocusedTitle,
                description: Copy.settingsViewerStartsFocusedSubtitle,
                showsDivider: true
            ) {
                Toggle("", isOn: $settings.viewerStartsFocused)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsViewerStartsFocusedTitle)
                    .accessibilityIdentifier("settingsViewerStartsFocusedToggle")
            }

            if PhotoViewerFilmstripAvailability.isEnabled {
                SettingsRow(
                    title: Copy.settingsViewerFilmstripDensityTitle,
                    description: Copy.settingsViewerFilmstripDensitySubtitle,
                    showsDivider: true
                ) {
                    SettingsSegmentedControl(
                        options: FilmstripDensity.allCases,
                        selection: $settings.viewerFilmstripDensity,
                        label: { $0.displayName },
                        accessibilityLabel: Copy.settingsViewerFilmstripDensityTitle,
                        accessibilityIdentifier: "settingsViewerFilmstripDensityPicker",
                        totalWidth: 168
                    )
                }
            }

            SettingsRow(
                title: Copy.settingsSlideshowIntervalTitle,
                description: Copy.settingsSlideshowIntervalSubtitle
            ) {
                Picker("", selection: $settings.slideshowInterval) {
                    ForEach(SlideshowInterval.allCases) { interval in
                        Text(interval.label).tag(interval)
                    }
                }
                .settingsMenuPickerStyle()
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Copy.settingsSlideshowIntervalTitle)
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
                value: value.wrappedValue,
                range: range,
                step: 1,
                width: 148,
                accessibilityLabel: title,
                accessibilityValue: "\(Int(value.wrappedValue))pt",
                accessibilityIdentifier: accessibilityIdentifier
            ) { value.wrappedValue = $0 }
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
