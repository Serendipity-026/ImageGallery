//
//  BrowserExtensionInstallSheet.swift
//  ImageGallery
//
//  The one-click install surface. Every step the app can finish alone runs as
//  soon as the sheet opens; the remaining steps say exactly what the person has
//  to do and offer the button that gets them there.
//

import Combine
import SwiftUI
import AppKit

struct BrowserExtensionInstallSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var flow: BrowserExtensionInstallFlow

    private let integration: BrowserExtensionIntegration

    init(
        target: BrowserExtensionInstallFlow.Target,
        integration: BrowserExtensionIntegration,
        hostInstaller: ChromiumHostInstaller
    ) {
        self.integration = integration
        _flow = State(initialValue: BrowserExtensionInstallFlow(
            target: target,
            integration: integration,
            hostInstaller: hostInstaller
        ))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Copy.settingsBrowserInstallTitle)
                    .font(Typography.title3)
                Text(flow.target.displayName)
                    .font(Typography.subheadline)
                    .foregroundStyle(Surface.textSecondary)
                Text(Copy.settingsBrowserInstallIntro)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: Spacing.md) {
                ForEach(visibleSteps) { step in
                    stepRow(step)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            #if DEBUG
            if case .safari = flow.target, integration.safariEnablement != .enabled {
                Label(
                    String(localized: "safariUnsignedDebugHelp", defaultValue: "如果测试版扩展未出现，请先运行 ImageGallery。未签名的开发构建：在 Safari“设置 > 高级”中打开“显示供网页开发者使用的功能”，再到“开发者”中勾选“允许未签名的扩展”。退出 Safari 后需重新勾选。"),
                    systemImage: "info.circle"
                )
                .font(Typography.settingsRowDescription)
                .foregroundStyle(Surface.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("settingsSafariDebugHelp")
            }
            #endif

            if let hint = flow.restartHint {
                Label(hint, systemImage: "arrow.clockwise")
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settingsBrowserInstallRestartHint")
            }

            if let notice = flow.notice {
                Text(notice)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("settingsBrowserInstallNotice")
            }

            if case .safari = flow.target, let notice = integration.notice, notice.isWarning {
                Text(notice.text)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settingsSafariInstallWarning")
            }

            Divider()

            HStack(spacing: Spacing.sm) {
                Label(flow.resultMessage, systemImage: outcomeIcon)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(outcomeTint)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: Spacing.md)

                if case .safari = flow.target {
                    Button(String(localized: "safariInstallRecheck", defaultValue: "重新检查")) {
                        Task { await flow.recheckSafari() }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(flow.isBusy || flow.outcome == .checking)
                    .accessibilityIdentifier("settingsSafariInstallRecheck")
                }

                if case .chromium = flow.target {
                    Button(Copy.settingsBrowserInstallRevealAction) {
                        integration.revealExtensionFolder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("settingsBrowserInstallRevealButton")
                }

                Button(Copy.settingsBrowserInstallCloseAction) { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("settingsBrowserInstallDoneButton")
            }
        }
        .padding(Spacing.xl)
        .frame(width: 560)
        .task {
            integration.clearNotice()
            await flow.refresh()
        }
        // Safari is the one target where the person leaves the sheet to finish,
        // so the state has to be re-read when they come back.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await flow.refresh() }
        }
    }

    // MARK: Rows

    /// The bundle step is a build-time fact: once it passes there is nothing
    /// left to read or do, and a permanently green row only pushes the steps
    /// that need the person further down the sheet. It still appears when it
    /// fails, because then it is the whole story.
    private var visibleSteps: [BrowserExtensionInstallFlow.Step] {
        flow.steps.filter { $0.kind != .bundle || !$0.state.isDone }
    }

    private var outcomeIcon: String {
        switch flow.outcome {
        case .failed: "exclamationmark.triangle"
        case .checking: "circle.dotted"
        case .complete: "checkmark.circle"
        case .needsUser: "hand.raised"
        }
    }

    private var outcomeTint: Color {
        switch flow.outcome {
        case .failed: Color(nsColor: .systemRed)
        case .checking, .complete, .needsUser: Surface.textSecondary
        }
    }

    @ViewBuilder
    private func stepRow(_ step: BrowserExtensionInstallFlow.Step) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            statusIcon(for: step.state)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(step.title)
                    .font(Typography.body)
                Text(detail(for: step.state))
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: Spacing.md)

            if let actionTitle = actionTitle(for: step) {
                Button(actionTitle) {
                    Task { await flow.perform(step.kind) }
                }
                // A step only offers a button when it is blocked on the
                // person, so it is always the prominent action in the sheet.
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(flow.isBusy)
                .accessibilityIdentifier("settingsBrowserInstallStepAction")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settingsBrowserInstallStep")
    }

    @ViewBuilder
    private func statusIcon(for state: BrowserExtensionInstallFlow.StepState) -> some View {
        switch state {
        case .pending:
            Image(systemName: "circle")
                .foregroundStyle(Surface.textSecondary)
                .frame(width: 16)
        case .running:
            ProgressView()
                .controlSize(.small)
                .frame(width: 16)
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color(nsColor: .systemGreen))
                .frame(width: 16)
        case .needsUser:
            Image(systemName: "hand.raised.circle")
                .foregroundStyle(Color(nsColor: .systemOrange))
                .frame(width: 16)
        case .failed:
            Image(systemName: "exclamationmark.octagon")
                .foregroundStyle(Color(nsColor: .systemRed))
                .frame(width: 16)
        }
    }

    private func detail(for state: BrowserExtensionInstallFlow.StepState) -> String {
        switch state {
        case .pending: Copy.settingsBrowserInstallStatePending
        case .running: Copy.settingsBrowserInstallStateRunning
        case .done(let detail): detail
        case .needsUser(let detail): detail
        case .failed(let detail): detail
        }
    }

    private func actionTitle(for step: BrowserExtensionInstallFlow.Step) -> String? {
        guard step.state.isNeedsUser else { return nil }
        switch step.kind {
        case .registerHost:
            return Copy.settingsBrowserInstallRegisterAction
        case .loadExtension:
            return Copy.settingsBrowserInstallLoadAction
        case .enable:
            return Copy.settingsBrowserInstallEnableAction
        case .bundle:
            return nil
        }
    }
}

// MARK: - Small helpers

extension BrowserExtensionInstallFlow.StepState {
    var isNeedsUser: Bool {
        if case .needsUser = self { return true }
        return false
    }

    var isDone: Bool {
        if case .done = self { return true }
        return false
    }
}
