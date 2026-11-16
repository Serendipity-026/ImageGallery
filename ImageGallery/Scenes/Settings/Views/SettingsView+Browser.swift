//
//  SettingsView+Browser.swift
//  ImageGallery
//
//  Browser settings: the Safari extension the app already ships, and the
//  Chromium folder the app can hand to a browser's "load unpacked" flow.
//

import Combine
import Foundation
import SwiftUI
import AppKit

struct BrowserSettingsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var integration = BrowserExtensionIntegration()

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Copy.settingsGroupSafariIntegration) {
                SettingsRow(
                    title: Copy.settingsBrowserSafariTitle,
                    description: safariDescription
                ) {
                    SafariStatusLabel(enablement: integration.safariEnablement)
                    SettingsActionButton(
                        integration.safariEnablement.isEnabled
                            ? Copy.settingsBrowserSafariManageAction
                            : Copy.settingsBrowserSafariEnableAction,
                        emphasis: .primary
                    ) {
                        Task { await integration.revealSafariExtensionSettings() }
                    }
                    .accessibilityIdentifier("settingsEnableSafariExtensionButton")
                }

                SettingsAvailabilityNotice(
                    Copy.settingsBrowserSafariManualNotice,
                    accessibilityIdentifier: "settingsSafariManualEnableNotice"
                )
            }

            SettingsGroup(title: Copy.settingsGroupChromiumIntegration) {
                SettingsRow(
                    title: Copy.settingsBrowserChromiumFolderTitle,
                    description: Copy.settingsBrowserChromiumFolderDescription
                ) {
                    SettingsActionButton(
                        Copy.settingsBrowserChromiumRevealAction,
                        emphasis: .secondary,
                        action: integration.revealExtensionFolder
                    )
                    .accessibilityIdentifier("settingsRevealChromiumExtensionButton")

                    SettingsActionButton(
                        Copy.settingsBrowserChromiumCopyPathAction,
                        emphasis: .secondary,
                        action: integration.copyExtensionFolderPath
                    )
                    .accessibilityIdentifier("settingsCopyChromiumExtensionPathButton")
                }

                ForEach(integration.chromiumBrowsers) { browser in
                    SettingsRow(title: browser.displayName) {
                        SettingsActionButton(
                            Copy.settingsBrowserChromiumOpenAction,
                            emphasis: .secondary
                        ) {
                            Task { await integration.openExtensionManager(for: browser) }
                        }
                        .accessibilityIdentifier("settingsOpenChromiumExtensionsButton")
                    }
                }

                if integration.chromiumBrowsers.isEmpty {
                    SettingsAvailabilityNotice(
                        Copy.settingsBrowserChromiumNoBrowser,
                        accessibilityIdentifier: "settingsChromiumBrowserMissingNotice"
                    )
                }

                SettingsAvailabilityNotice(
                    Copy.settingsBrowserChromiumHostNotice,
                    accessibilityIdentifier: "settingsChromiumHostNotice"
                )
            }

            if let notice = integration.notice {
                BrowserExtensionNoticeRow(notice: notice)
                    .transition(.opacity)
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: integration.notice?.id
        )
        .task { await integration.refresh() }
        // The usual sequence is "leave for Safari, switch the extension on,
        // come back", so re-reading the state on activation is what keeps the
        // row from showing a stale answer.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await integration.refreshSafariEnablement() }
        }
    }

    private var safariDescription: String {
        switch integration.safariEnablement {
        case .enabled: Copy.settingsBrowserSafariEnabledDescription
        case .disabled: Copy.settingsBrowserSafariDescription
        case .unknown: Copy.settingsBrowserSafariUnknownDescription
        }
    }
}

// MARK: - Rows

private struct SafariStatusLabel: View {
    let enablement: SafariExtensionEnablement

    var body: some View {
        Label(text, systemImage: icon)
            .font(Typography.caption)
            .foregroundStyle(tint)
            .labelStyle(.titleAndIcon)
            .accessibilityIdentifier("settingsSafariExtensionStatus")
    }

    private var text: String {
        switch enablement {
        case .enabled: Copy.settingsBrowserSafariStatusEnabled
        case .disabled: Copy.settingsBrowserSafariStatusDisabled
        case .unknown: Copy.settingsBrowserSafariStatusUnknown
        }
    }

    private var icon: String {
        switch enablement {
        case .enabled: "checkmark.circle.fill"
        case .disabled: "circle"
        case .unknown: "questionmark.circle"
        }
    }

    private var tint: Color {
        // Green is the system's own "active" affordance in Settings-style
        // panes; the other two states stay at secondary weight so the enabled
        // state is the only one that draws the eye.
        enablement.isEnabled ? Color(nsColor: .systemGreen) : Surface.textSecondary
    }
}

private struct BrowserExtensionNoticeRow: View {
    let notice: BrowserExtensionIntegration.Notice

    var body: some View {
        Label(notice.text, systemImage: notice.isWarning ? "exclamationmark.triangle" : "checkmark.circle")
            .font(Typography.settingsRowDescription)
            .foregroundStyle(notice.isWarning ? Color(nsColor: .systemOrange) : Surface.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
            .accessibilityIdentifier("settingsBrowserExtensionNotice")
    }
}
