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

                ThumbnailLayoutPreview(
                    thumbnailSize: settings.thumbnailSize,
                    spacing: settings.thumbnailSpacing,
                    cornerRadius: settings.thumbnailCornerRadius
                )
                .frame(maxWidth: .infinity)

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

/// A deliberately abstract inline layout swatch. It follows the same two-column
/// form rhythm as every other preference row, so live feedback stays useful
/// without becoming a competing settings card.
private struct ThumbnailLayoutPreview: View {
    let thumbnailSize: Double
    let spacing: Double
    let cornerRadius: Double

    private var scale: CGFloat {
        let normalized = (thumbnailSize - 50) / (240 - 50)
        return 0.68 + CGFloat(normalized) * 0.32
    }

    private var cardSize: CGFloat {
        52 * scale
    }

    private var previewSpacing: CGFloat {
        5 + CGFloat(spacing - 2) * 0.45
    }

    private var previewCornerRadius: CGFloat {
        min(CGFloat(cornerRadius) * scale, cardSize / 3)
    }

    var body: some View {
        HStack(alignment: .center, spacing: SettingsLayoutMetrics.labelToControlSpacing) {
            Label(Copy.settingsThumbnailSizeHelpTooltip, systemImage: "rectangle.grid.3x2")
                .font(Typography.settingsRowTitle)
                .foregroundStyle(Surface.textPrimary)
                .frame(
                    minWidth: SettingsLayoutMetrics.minimumTextColumnWidth,
                    maxWidth: SettingsLayoutMetrics.textColumnWidth,
                    alignment: .leading
                )

            HStack(spacing: previewSpacing) {
                previewTile(symbol: "photo")
                previewTile(symbol: "mountain.2")
                previewTile(symbol: "sun.max")
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            Text("\(Int(thumbnailSize)) pt")
                .font(Typography.captionMono)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: 42, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: SettingsLayoutMetrics.thumbnailPreviewHeight)
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.settingsThumbnailSizeHelpTooltip)
        .accessibilityValue("\(Int(thumbnailSize))pt")
    }

    private func previewTile(symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: max(11, cardSize * 0.28), weight: .medium))
            .foregroundStyle(Surface.textSecondary)
            .frame(width: cardSize, height: cardSize * 0.72)
            .background(Surface.thumbnailPlaceholder, in: RoundedRectangle(cornerRadius: previewCornerRadius, style: .continuous))
    }
}
