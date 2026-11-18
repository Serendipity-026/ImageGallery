//
//  BrowserExtensionInstallFlow.swift
//  ImageGallery
//
//  Drives the one-click install: it resolves every step it can perform alone,
//  and names the ones that need the person. The state machine is intentionally
//  flat — a settings-sized flow does not justify a graph — but each step
//  carries its own outcome so a failure never collapses the whole run into one
//  opaque error.
//

import AppKit
import Foundation
import Observation
import os

@MainActor
@Observable
final class BrowserExtensionInstallFlow {
    enum Target: Identifiable, Hashable {
        case safari
        case chromium(ChromiumBrowser)

        var id: String {
            switch self {
            case .safari: "safari"
            case .chromium(let browser): browser.id
            }
        }

        var displayName: String {
            switch self {
            case .safari: "Safari"
            case .chromium(let browser): browser.displayName
            }
        }
    }

    enum StepState: Equatable {
        case pending
        case running
        case done(String)
        /// The step cannot proceed without the person doing one concrete thing.
        case needsUser(String)
        case failed(String)
    }

    struct Step: Identifiable, Equatable {
        enum Kind: String {
            case bundle
            case registerHost
            case loadExtension
            case enable
            case verify
        }

        let kind: Kind
        var title: String
        var state: StepState

        var id: String { kind.rawValue }
    }

    let target: Target
    private let integration: BrowserExtensionIntegration
    private let hostInstaller: ChromiumHostInstaller
    /// Bundle probes are injected so the branch logic can be exercised without
    /// a browser, a built extension folder, or a signed appex on the machine.
    ///
    /// Both are `@MainActor` explicitly rather than by project default: default
    /// argument expressions are evaluated outside the actor, so without the
    /// annotation the defaults cannot reach the isolated bundle lookups.
    private let chromiumExtensionFolder: @MainActor () -> URL?
    private let safariExtensionBundle: @MainActor () -> URL?

    private(set) var steps: [Step] = []
    private(set) var isBusy = false
    private(set) var notice: String?

    init(
        target: Target,
        integration: BrowserExtensionIntegration,
        hostInstaller: ChromiumHostInstaller,
        chromiumExtensionFolder: @escaping @MainActor () -> URL? = { ChromiumHostInstaller.extensionFolder() },
        safariExtensionBundle: @escaping @MainActor () -> URL? = { BrowserExtensionIntegration.safariExtensionBundleURL }
    ) {
        self.target = target
        self.integration = integration
        self.hostInstaller = hostInstaller
        self.chromiumExtensionFolder = chromiumExtensionFolder
        self.safariExtensionBundle = safariExtensionBundle
        self.steps = Self.initialSteps(for: target)
    }

    // MARK: Derived

    /// The footer's verdict. Kept as one value instead of three independent
    /// booleans so the icon and the sentence can never disagree — "checkmark"
    /// next to "still checking" was exactly what fell out of computing them
    /// separately.
    enum Outcome: Equatable {
        case checking
        case complete
        case needsUser(Int)
        case failed
    }

    var outcome: Outcome {
        if hasFailure { return .failed }
        // Before the first probe answers every step is still `.pending`;
        // calling that "complete" or "needs you" would both be wrong.
        if steps.contains(where: { $0.state == .pending || $0.state == .running }) {
            return .checking
        }
        if remainingUserSteps > 0 { return .needsUser(remainingUserSteps) }
        return .complete
    }

    var remainingUserSteps: Int {
        steps.count { if case .needsUser = $0.state { true } else { false } }
    }

    var hasFailure: Bool {
        steps.contains { if case .failed = $0.state { true } else { false } }
    }

    var resultMessage: String {
        switch outcome {
        case .failed: Copy.settingsBrowserInstallResultFailed
        case .checking: Copy.settingsBrowserInstallResultChecking
        case .complete: Copy.settingsBrowserInstallResultComplete
        // `%ld`, not `%@`: an Int handed to `%@` is read as an object pointer
        // and segfaults inside CFStringAppendFormat.
        case .needsUser(let count):
            String(format: Copy.settingsBrowserInstallResultPending, count)
        }
    }

    // MARK: Lifecycle

    private static func initialSteps(for target: Target) -> [Step] {
        let kinds: [Step.Kind] = switch target {
        case .safari: [.bundle, .enable, .verify]
        case .chromium: [.bundle, .registerHost, .loadExtension]
        }
        return kinds.map { kind in
            Step(kind: kind, title: title(for: kind), state: .pending)
        }
    }

    private static func title(for kind: Step.Kind) -> String {
        switch kind {
        case .bundle: Copy.settingsBrowserInstallStepBundle
        case .registerHost: Copy.settingsBrowserInstallStepRegisterHost
        case .loadExtension: Copy.settingsBrowserInstallStepLoad
        case .enable: Copy.settingsBrowserInstallStepEnable
        case .verify: Copy.settingsBrowserInstallStepVerify
        }
    }

    /// Re-resolves every step that can be answered without asking the person,
    /// then leaves the rest in `needsUser`.
    func refresh() async {
        switch target {
        case .safari:
            await integration.refreshSafariEnablement()
            setState(.bundle, to: Self.bundleState(
                for: target,
                chromiumExtensionFolder: chromiumExtensionFolder,
                safariExtensionBundle: safariExtensionBundle
            ))
            setState(.enable, to: safariEnableState())
            setState(.verify, to: safariVerifyState())
        case .chromium(let browser):
            setState(.bundle, to: Self.bundleState(
                for: target,
                chromiumExtensionFolder: chromiumExtensionFolder,
                safariExtensionBundle: safariExtensionBundle
            ))
            setState(.registerHost, to: hostState(for: browser))
            // Chromium reports nothing about an unpacked extension, so this
            // step stays a person's job and is never guessed at.
            setState(.loadExtension, to: .needsUser(Copy.settingsBrowserInstallLoadDetail))
        }
    }

    // MARK: Actions

    func perform(_ kind: Step.Kind) async {
        guard !isBusy else { return }
        switch kind {
        case .enable:
            await integration.revealSafariExtensionSettings()
            await refresh()
        case .registerHost:
            guard case .chromium(let browser) = target else { return }
            await registerHost(for: browser)
        case .loadExtension:
            guard case .chromium(let browser) = target else { return }
            await openExtensionManagerAndCopyPath(for: browser)
        case .bundle, .verify:
            await refresh()
        }
    }

    private func registerHost(for browser: ChromiumBrowser) async {
        isBusy = true
        // A retry must not inherit the previous attempt's verdict — "cancelled"
        // left on screen after a successful second try reads like a failure.
        notice = nil
        setState(.registerHost, to: .running)
        defer { isBusy = false }
        do {
            let manifestURL = try hostInstaller.install(for: browser)
            notice = String(format: Copy.settingsBrowserInstallHostDone, manifestURL.lastPathComponent)
            setState(.registerHost, to: .done(Copy.settingsBrowserInstallHostDoneShort))
        } catch is CancellationError {
            notice = Copy.settingsBrowserInstallHostCancelled
            setState(.registerHost, to: hostState(for: browser))
        } catch {
            notice = error.localizedDescription
            setState(.registerHost, to: .failed(error.localizedDescription))
        }
    }

    private func openExtensionManagerAndCopyPath(for browser: ChromiumBrowser) async {
        integration.copyExtensionFolderPath()
        await integration.openExtensionManager(for: browser)
        // Copying is the part that makes the browser's own panel a two-click
        // job, so report it rather than leaving the clipboard change silent.
        if let folder = ChromiumHostInstaller.extensionFolder() {
            notice = String(format: Copy.settingsBrowserInstallPathCopiedDetail, folder.path)
        }
    }

    // MARK: Step resolution

    /// Which bundle artifact backs this target, and whether it shipped.
    ///
    /// Pure and static so the branch can be checked without a browser, a built
    /// extension folder, or a signed appex. The two halves ship differently —
    /// Chromium gets a folder handed to the browser, Safari gets an appex
    /// compiled into `Contents/PlugIns` — so conflating them reported a failure
    /// for whichever half was not involved.
    static func bundleState(
        for target: Target,
        chromiumExtensionFolder: @MainActor () -> URL?,
        safariExtensionBundle: @MainActor () -> URL?
    ) -> StepState {
        switch target {
        case .chromium:
            return chromiumExtensionFolder() != nil
                ? .done(Copy.settingsBrowserInstallBundleReady)
                : .failed(Copy.settingsBrowserInstallMissingExtension)
        case .safari:
            return safariExtensionBundle() != nil
                ? .done(Copy.settingsBrowserInstallBundleReady)
                : .failed(Copy.settingsBrowserInstallMissingSafariExtension)
        }
    }

    private func safariEnableState() -> StepState {
        integration.safariEnablement.isEnabled
            ? .done(Copy.settingsBrowserInstallEnableDone)
            : .needsUser(Copy.settingsBrowserInstallEnableDetail)
    }

    private func safariVerifyState() -> StepState {
        switch integration.safariEnablement {
        case .enabled: .done(Copy.settingsBrowserInstallVerifyDone)
        case .disabled, .unknown: .needsUser(Copy.settingsBrowserInstallVerifyPending)
        }
    }

    private func hostState(for browser: ChromiumBrowser) -> StepState {
        switch hostInstaller.state(for: browser) {
        case .installed:
            return .done(Copy.settingsBrowserInstallHostDoneShort)
        case .notInstalled:
            return .needsUser(Copy.settingsBrowserInstallHostMissing)
        case .outdated:
            return .needsUser(Copy.settingsBrowserInstallHostOutdated)
        case .needsPermission:
            return .needsUser(Copy.settingsBrowserInstallHostNeedsGrant)
        case .unavailable(let reason):
            return .failed(reason)
        }
    }

    private func setState(_ kind: Step.Kind, to state: StepState) {
        guard let index = steps.firstIndex(where: { $0.kind == kind }) else { return }
        steps[index].state = state
    }
}
