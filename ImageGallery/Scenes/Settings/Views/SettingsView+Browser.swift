//
//  SettingsView+Browser.swift
//  ImageGallery
//
//  Browser settings: one entry point per browser that runs the install flow,
//  plus the folder hand-off that makes the browser's own "load unpacked" panel
//  a two-click job.
//

import Combine
import Foundation
import SwiftUI
import AppKit

struct BrowserSettingsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var integration = BrowserExtensionIntegration()
    @State private var hostInstaller = ChromiumHostInstaller()
    @State private var installTarget: BrowserExtensionInstallFlow.Target?
    @State private var hostStates: [String: ChromiumHostInstaller.State] = [:]

    var body: some View {
        SettingsPane(title: SettingsCategory.browser.title) {
            SettingsSection {
                SettingsRow(
                    title: Copy.Import.settingsBrowserSafariTitle,
                    description: safariDescription
                ) {
                    SafariStatusLabel(enablement: integration.safariEnablement)
                    FormActionButton(
                        Copy.Import.settingsBrowserInstallEntryAction,
                        emphasis: .primary
                    ) {
                        installTarget = .safari
                    }
                    .accessibilityIdentifier("settingsInstallSafariExtensionButton")
                }
            } header: {
                Text(Copy.Import.settingsGroupSafariIntegration)
            } footer: {
                // Footnotes belong to the section, not to a row: a bare notice
                // row renders inside the control column, leaving the label
                // column blank and making the text look detached from the card.
                SettingsAvailabilityNotice(
                    Copy.Import.settingsBrowserSafariManualNotice,
                    accessibilityIdentifier: "settingsSafariManualEnableNotice"
                )
            }

            SettingsSection {
                SettingsRow(
                    title: Copy.Import.settingsBrowserChromiumFolderTitle,
                    description: Copy.Import.settingsBrowserChromiumFolderDescription,
                    showsDivider: !integration.chromiumBrowsers.isEmpty
                ) {
                    FormActionButton(
                        Copy.Import.settingsBrowserChromiumRevealAction,
                        emphasis: .secondary,
                        action: integration.revealExtensionFolder
                    )
                    .accessibilityIdentifier("settingsRevealChromiumExtensionButton")

                    FormActionButton(
                        Copy.Import.settingsBrowserChromiumCopyPathAction,
                        emphasis: .secondary,
                        action: integration.copyExtensionFolderPath
                    )
                    .accessibilityIdentifier("settingsCopyChromiumExtensionPathButton")
                }

                ForEach(Array(integration.chromiumBrowsers.enumerated()), id: \.element.id) { index, browser in
                    SettingsRow(
                        title: browser.displayName,
                        showsDivider: index < integration.chromiumBrowsers.count - 1
                    ) {
                        ChromiumHostBadge(state: hostStates[browser.id])
                        FormActionButton(
                            Copy.Import.settingsBrowserInstallEntryAction,
                            emphasis: .secondary
                        ) {
                            installTarget = .chromium(browser)
                        }
                        .accessibilityIdentifier("settingsInstallChromiumExtensionButton")
                    }
                }
            } header: {
                Text(Copy.Import.settingsGroupChromiumIntegration)
            } footer: {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    if integration.chromiumBrowsers.isEmpty {
                        SettingsAvailabilityNotice(
                            Copy.Import.settingsBrowserChromiumNoBrowser,
                            accessibilityIdentifier: "settingsChromiumBrowserMissingNotice"
                        )
                    }
                    SettingsAvailabilityNotice(
                        Copy.Import.settingsBrowserChromiumHostNotice,
                        accessibilityIdentifier: "settingsChromiumHostNotice"
                    )
                    SettingsAvailabilityNotice(
                        String(localized: "settingsChromiumExtensionUnverified", defaultValue: "浏览器扩展的加载和连接状态无法在此自动确认。请按安装指引加载扩展，再尝试收集图片。"),
                        accessibilityIdentifier: "settingsChromiumExtensionUnverifiedNotice"
                    )
                }
            }

            if let notice = integration.notice {
                BrowserExtensionNoticeRow(notice: notice)
            }

            SettingsSection(Copy.Feedback.settingsHelpLabel) {
                SettingsRow(title: Copy.Settings.settingsBrowserHelpTitle, description: Copy.Settings.settingsBrowserHelpDetail) {
                    SettingsBrowserHelpLinks()
                }
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: integration.notice?.id
        )
        .sheet(item: $installTarget, onDismiss: refreshHostStates) { target in
            BrowserExtensionInstallSheet(
                target: target,
                integration: integration,
                hostInstaller: hostInstaller
            )
        }
        .task {
            await integration.refresh()
            refreshHostStates()
        }
        // The usual sequence is "leave for Safari, switch the extension on,
        // come back", so re-reading the state on activation is what keeps the
        // row from showing a stale answer.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await integration.refreshSafariEnablement() }
            refreshHostStates()
        }
    }

    private var safariDescription: String {
        switch integration.safariEnablement {
        case .enabled: Copy.Import.settingsBrowserSafariEnabledDescription
        case .disabled: Copy.Import.settingsBrowserSafariDescription
        case .unknown: Copy.Import.settingsBrowserSafariUnknownDescription
        }
    }

    /// `state(for:)` reads the file system through a security-scoped bookmark,
    /// which is too expensive to run on every body evaluation. Snapshot it when
    /// the page appears, when the app activates, and after the sheet closes.
    private func refreshHostStates() {
        var snapshot: [String: ChromiumHostInstaller.State] = [:]
        for browser in integration.chromiumBrowsers {
            snapshot[browser.id] = hostInstaller.state(for: browser)
        }
        hostStates = snapshot
    }
}

// MARK: - Rows

/// A quiet closing row for the browser pane: the install flow handles the
/// mechanics, while these links answer "what is this?" and "it broke".
private struct SettingsBrowserHelpLinks: View {
    var body: some View {
        if let docsURL = URL(string: SettingsLinks.helpDocs) {
            Link(Copy.Feedback.settingsHelpDocs, destination: docsURL)
                .buttonStyle(FormActionButtonStyle(emphasis: .secondary))
                .accessibilityIdentifier("settingsHelpDocsLink")
        }
        if let issuesURL = URL(string: SettingsLinks.issueTracker) {
            Link(Copy.Feedback.settingsIssueTracker, destination: issuesURL)
                .buttonStyle(FormActionButtonStyle(emphasis: .secondary))
                .accessibilityIdentifier("settingsIssueTrackerLink")
        }
    }
}

private struct SafariStatusLabel: View {
    let enablement: SafariExtensionEnablement

    var body: some View {
        HStack(spacing: Spacing.xsPlus) {
            Image(systemName: icon)
                .foregroundStyle(iconTint)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(textTint)
        }
        .font(Typography.caption)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settingsSafariExtensionStatus")
    }

    private var text: String {
        switch enablement {
        case .enabled: Copy.Import.settingsBrowserSafariStatusEnabled
        case .disabled: Copy.Import.settingsBrowserSafariStatusDisabled
        case .unknown: Copy.Import.settingsBrowserSafariStatusUnknown
        }
    }

    private var icon: String {
        switch enablement {
        case .enabled: "checkmark.circle.fill"
        case .disabled: "circle"
        case .unknown: "questionmark.circle"
        }
    }

    private var iconTint: Color {
        // The icon keeps the system's "active" green as a small semantic
        // accent, but the status word stays in product ink: system green as
        // 11pt text is too light on the paper canvas. The other states remain
        // secondary so the enabled state is the only one that draws the eye.
        enablement.isEnabled ? Surface.success : Surface.textSecondary
    }

    private var textTint: Color {
        enablement.isEnabled ? Surface.textPrimary : Surface.textSecondary
    }
}

private struct ChromiumHostBadge: View {
    let state: ChromiumHostInstaller.State?

    var body: some View {
        if let text {
            Text(text)
                .font(Typography.caption)
                // The words already carry the state; keep them in product ink
                // instead of small green text that misses 4.5:1.
                .foregroundStyle(state?.isInstalled == true ? Surface.textPrimary : Surface.textSecondary)
                .accessibilityIdentifier("settingsChromiumHostBadge")
        }
    }

    private var text: String? {
        switch state {
        case .installed: String(localized: "settingsChromiumHostInstalled", defaultValue: "通信组件已登记")
        case .notInstalled: String(localized: "settingsChromiumHostNotInstalled", defaultValue: "通信组件未登记")
        case .needsPermission: String(localized: "settingsChromiumHostNeedsPermission", defaultValue: "通信组件需要重新授权")
        case .outdated: String(localized: "settingsChromiumHostOutdated", defaultValue: "通信组件需要更新")
        case .unavailable: String(localized: "settingsChromiumHostUnavailable", defaultValue: "通信组件不可用")
        case .none: String(localized: "settingsChromiumHostChecking", defaultValue: "正在检查通信组件…")
        }
    }
}

private struct BrowserExtensionNoticeRow: View {
    let notice: BrowserExtensionIntegration.Notice

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xsPlus) {
            Image(systemName: notice.isWarning ? "exclamationmark.triangle" : "checkmark.circle")
                .foregroundStyle(notice.isWarning ? Surface.warningOrange : Surface.textSecondary)
                .accessibilityHidden(true)
            Text(notice.text)
                .foregroundStyle(notice.isWarning ? Surface.textPrimary : Surface.textSecondary)
        }
        .font(Typography.settingsRowDescription)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settingsBrowserExtensionNotice")
    }
}

extension ChromiumHostInstaller.State {
    var isInstalled: Bool {
        if case .installed = self { return true }
        return false
    }
}
