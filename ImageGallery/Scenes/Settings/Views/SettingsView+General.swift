//
//  SettingsView+General.swift
//  ImageGallery
//
//  General settings: startup view, default sort, data location, and reset.

import Foundation
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var settings: UserSettings
    let onRequestResetAll: () -> Void

    var body: some View {
        SettingsPane(title: SettingsCategory.general.title) {
            SettingsSection(Copy.Settings.settingsGroupInterface) {
                SettingsRow(
                    title: Copy.Settings.settingsLanguageTitle,
                    description: Copy.Settings.settingsLanguageSubtitle,
                    showsDivider: true
                ) {
                    Picker("", selection: $settings.appLanguage) {
                        ForEach(Language.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.Settings.settingsLanguageTitle)
                    .accessibilityIdentifier("settingsLanguagePicker")
                }

                SettingsRow(
                    title: Copy.Feedback.settingsAppearanceLabel,
                    description: Copy.Settings.settingsAppearanceSubtitle,
                ) {
                    SettingsSegmentedControl(
                        options: AppearanceMode.allCases,
                        selection: $settings.appAppearanceMode,
                        label: { $0.displayName },
                        accessibilityLabel: Copy.Feedback.settingsAppearanceLabel,
                        accessibilityIdentifier: "settingsAppearancePicker",
                        totalWidth: SettingsLayoutMetrics.valueWidth
                    )
                }
            }

            SettingsSection {
                SettingsRow(
                    title: Copy.Settings.settingsThumbnailModeTitle,
                    showsDivider: true
                ) {
                    Picker("", selection: $settings.appViewMode) {
                        ForEach(ViewMode.allCases) { mode in
                            Label(mode.label, systemImage: mode.icon).tag(mode)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.Settings.settingsThumbnailModeTitle)
                    .accessibilityIdentifier("settingsViewModePicker")
                }

                SettingsRow(
                    title: Copy.Settings.settingsDefaultSortTitle
                ) {
                    Picker("", selection: $settings.sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.label).tag(option.rawValue)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.Settings.settingsDefaultSortTitle)
                    .accessibilityIdentifier("settingsDefaultSortPicker")
                }
            } header: {
                Text(Copy.Settings.settingsGroupDefaultBehavior)
            } footer: {
                Text(Copy.Settings.settingsDefaultBehaviorSubtitle)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsSection(Copy.Settings.settingsCategoryAdvanced) {
                SettingsAdvancedVisibilityRow(isEnabled: $settings.showsAdvancedSettings)
            }

            SettingsSection(Copy.Settings.settingsCategoryRecovery, recovery: true) {
                SettingsRow(
                    title: Copy.Feedback.settingsResetAllLabel,
                    description: Copy.Feedback.settingsResetConfirmMessage
                ) {
                    // This resets preferences only. Reserve destructive red for
                    // actions that remove photos or user data; confirmation stays
                    // in the alert below.
                    FormActionButton(
                        Copy.Feedback.settingsResetAll,
                        emphasis: .secondary,
                        action: onRequestResetAll
                    )
                        .accessibilityIdentifier("settingsResetAllButton")
                        .help(Copy.Feedback.settingsResetAllTooltip)
                }
            }
        }
    }
}
