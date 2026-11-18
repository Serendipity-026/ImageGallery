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
            thumbnailControls
            displayControls
            advancedControls
            viewerControls

            Section(Copy.settingsCategoryRecovery) {
                SettingsRow(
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
        Section {
            SettingsRow(
                title: Copy.settingsThumbnailRowHeightTitle,
                // The page-level notice already explains when grid-only
                // preferences take effect. Keep the row description focused
                // on what this individual control changes.
                description: Copy.settingsThumbnailRowHeightSubtitle
            ) {
                Picker("", selection: thumbnailDensity) {
                    ForEach(ThumbnailDensity.allCases) { density in
                        Text(density.label).tag(density)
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
        Section(Copy.settingsGroupDisplay) {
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
        Section(Copy.settingsCategoryAdvanced) {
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
        Section(Copy.settingsViewerSettingsGroup) {
            SettingsRow(
                title: Copy.settingsViewerFilmstripVisibilityTitle,
                description: Copy.settingsViewerFilmstripVisibilitySubtitle
            ) {
                Toggle("", isOn: $settings.viewerFilmstripVisible)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsViewerFilmstripVisibilityTitle)
                    .accessibilityIdentifier("settingsViewerFilmstripVisibleToggle")
            }

            SettingsRow(
                title: Copy.settingsViewerStartsFocusedTitle,
                description: Copy.settingsViewerStartsFocusedSubtitle
            ) {
                Toggle("", isOn: $settings.viewerStartsFocused)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsViewerStartsFocusedTitle)
                    .accessibilityIdentifier("settingsViewerStartsFocusedToggle")
            }

            SettingsRow(
                title: Copy.settingsViewerFilmstripDensityTitle,
                description: Copy.settingsViewerFilmstripDensitySubtitle
            ) {
                Picker("", selection: $settings.viewerFilmstripDensity) {
                    ForEach(FilmstripDensity.allCases) { density in
                        Text(density.displayName).tag(density)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel(Copy.settingsViewerFilmstripDensityTitle)
                .accessibilityIdentifier("settingsViewerFilmstripDensityPicker")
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
                .pickerStyle(.menu)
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
        accessibilityIdentifier: String
    ) -> some View {
        SettingsRow(
            title: title,
            description: description
        ) {
            Slider(value: value, in: range, step: 1)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(title)
                .accessibilityValue("\(Int(value.wrappedValue))pt")
                .accessibilityIdentifier(accessibilityIdentifier)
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
