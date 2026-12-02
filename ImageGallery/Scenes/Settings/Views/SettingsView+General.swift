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
            SettingsSection(Copy.settingsGroupInterface) {
                SettingsRow(
                    title: Copy.settingsLanguageTitle,
                    description: Copy.settingsLanguageSubtitle,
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
                    .accessibilityLabel(Copy.settingsLanguageTitle)
                    .accessibilityIdentifier("settingsLanguagePicker")
                }

                SettingsRow(
                    title: Copy.settingsAppearanceLabel,
                    description: Copy.settingsAppearanceSubtitle,
                ) {
                    Picker("", selection: $settings.appAppearanceMode) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityLabel(Copy.settingsAppearanceLabel)
                    .accessibilityIdentifier("settingsAppearancePicker")
                }
            }

            SettingsSection(Copy.settingsGroupDefaultBehavior) {
                SettingsRow(
                    title: Copy.settingsThumbnailModeTitle,
                    description: Copy.settingsThumbnailModeSubtitle,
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
                    .accessibilityLabel(Copy.settingsThumbnailModeTitle)
                    .accessibilityIdentifier("settingsViewModePicker")
                }

                SettingsRow(
                    title: Copy.settingsDefaultSortTitle,
                    description: Copy.settingsDefaultSortSubtitle,
                ) {
                    Picker("", selection: $settings.sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.label).tag(option.rawValue)
                        }
                    }
                    .settingsMenuPickerStyle()
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsDefaultSortTitle)
                    .accessibilityIdentifier("settingsDefaultSortPicker")
                }
            }

            SettingsSection(Copy.settingsCategoryRecovery) {
                SettingsRow(
                    title: Copy.settingsResetAllLabel,
                    description: Copy.settingsResetConfirmMessage
                ) {
                    // This resets preferences only. Reserve destructive red for
                    // actions that remove photos or user data; confirmation stays
                    // in the alert below.
                    SettingsActionButton(
                        Copy.settingsResetAll,
                        emphasis: .secondary,
                        action: onRequestResetAll
                    )
                        .accessibilityIdentifier("settingsResetAllButton")
                        .help(Copy.settingsResetAllTooltip)
                }
            }
        }
    }
}
