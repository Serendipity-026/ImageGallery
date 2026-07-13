//
//  SettingsView+General.swift
//  ImageGallery
//
//  General settings: startup view, default sort, data location, and reset.

import Foundation
import SwiftUI
import AppKit

struct GeneralSettingsView: View {
    @Bindable var settings: UserSettings
    let onResetAll: () -> Void

    var body: some View {
        Form {
            SettingsSection(
                title: Copy.settingsDefaultStartupViewTitle,
                subtitle: Copy.settingsDefaultStartupViewSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDefaultStartupViewTitle,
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
                    .accessibilityLabel(Copy.settingsDefaultStartupViewTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsDefaultSortTitle,
                subtitle: Copy.settingsDefaultSortSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDefaultSortTitle,
                    description: nil
                ) {
                    Picker("", selection: $settings.sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.label).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(Copy.settingsDefaultSortTitle)
                }
            }

            SettingsSection(
                title: Copy.settingsDataLocationTitle,
                subtitle: Copy.settingsDataLocationSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsDataLocationTitle,
                    description: nil
                ) {
                    HStack(spacing: Spacing.sm) {
                        Text(Self.dataFolderPath())
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 280, alignment: .leading)
                            .textSelection(.enabled)
                        Button(Copy.settingsShowInFinder) {
                            Self.openDataFolderInFinder()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            SettingsSection(
                title: Copy.settingsResetAllLabel,
                subtitle: nil
            ) {
                PhotosSettingRow(
                    title: Copy.settingsResetAllLabel,
                    description: nil
                ) {
                    Button(Copy.settingsResetAll, role: .destructive, action: onResetAll)
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                }
            }
        }
        .formStyle(.grouped)
    }

    // Match the app's persistent Application Support/ImageGallery location.
    private static func dataFolderPath() -> String {
        let fm = FileManager.default
        if let appSupport = try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        ) {
            return appSupport.appendingPathComponent("ImageGallery", isDirectory: true).path
        }
        return NSHomeDirectory()
    }

    private static func openDataFolderInFinder() {
        let fm = FileManager.default
        let folder: URL
        if let appSupport = try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) {
            folder = appSupport.appendingPathComponent("ImageGallery", isDirectory: true)
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        } else {
            folder = URL(fileURLWithPath: NSHomeDirectory())
        }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}
