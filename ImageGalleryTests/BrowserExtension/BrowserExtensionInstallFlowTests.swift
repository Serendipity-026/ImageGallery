//
//  BrowserExtensionInstallFlowTests.swift
//  ImageGalleryTests
//
//  The sheet's footer is computed from the step list, and getting that wrong is
//  not cosmetic: an Int passed to a `%@` placeholder segfaults inside
//  CFStringAppendFormat, which took the whole app down the moment the install
//  sheet opened. These tests pin the two properties that regression violated —
//  the footer never claims a verdict before probing, and the count path formats
//  cleanly.
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
struct BrowserExtensionInstallFlowTests {

    private func makeInstaller() -> ChromiumHostInstaller {
        let suite = UserDefaults(suiteName: "ig.tests.flow.\(UUID().uuidString)")!
        return ChromiumHostInstaller(defaults: suite)
    }

    private func makeChromiumBrowser() -> ChromiumBrowser {
        ChromiumBrowser(
            id: "com.google.Chrome",
            displayName: "Google Chrome",
            applicationURL: URL(fileURLWithPath: "/Applications/Google Chrome.app")
        )
    }

    // MARK: Step list

    @Test func chromiumSteps_runBundleHostThenLoad() {
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        #expect(flow.steps.map(\.kind) == [.bundle, .registerHost, .loadExtension])
    }

    @Test func safariUnknownStateIsNotReportedAsDisabled() {
        #expect(BrowserExtensionInstallFlow.safariEnableState(for: .unknown) == .needsUser(Copy.Import.settingsBrowserSafariUnknownDescription))
        #expect(BrowserExtensionInstallFlow.safariEnableState(for: .disabled) == .needsUser(Copy.Import.settingsBrowserInstallEnableDetail))
        #expect(BrowserExtensionInstallFlow.safariEnableState(for: .enabled) == .done(Copy.Import.settingsBrowserInstallEnableDone))
    }

    @Test func safariSteps_runBundleThenEnable() {
        let flow = BrowserExtensionInstallFlow(
            target: .safari,
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        #expect(flow.steps.map(\.kind) == [.bundle, .enable])
    }

    // MARK: Footer verdict

    @Test func freshFlow_reportsCheckingRatherThanAVerdict() {
        // Every step starts `.pending`. Saying "complete" or "needs you" there
        // was the bug the screenshot caught: a checkmark next to "still
        // checking" is impossible if the icon and sentence share one value.
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        #expect(flow.outcome == .checking)
        #expect(flow.resultMessage == Copy.Import.settingsBrowserInstallResultChecking)
    }

    @Test func refresh_replacesCheckingWithARealVerdict() async {
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        await flow.refresh()
        #expect(flow.outcome != .checking)
        #expect(!flow.steps.contains { $0.state == .pending })
    }

    @Test func resultMessage_formatsThePendingCount() async {
        // Reaching `.needsUser` is what pulls the localized count through
        // `String(format:)`. A `%@` placeholder here crashes the process, so
        // simply evaluating the message is the regression guard.
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        await flow.refresh()

        let message = flow.resultMessage
        #expect(!message.isEmpty)

        if case .needsUser(let count) = flow.outcome {
            #expect(count > 0)
            #expect(message.contains("\(count)"))
        }
    }

    @Test func eachStepOffersAtMostOneAction() async {
        // The sheet renders a button only for `needsUser`; a step that is both
        // done and blocked would produce two contradictory rows.
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        await flow.refresh()
        for step in flow.steps {
            if case .needsUser(let detail) = step.state {
                #expect(!detail.isEmpty, "\(step.kind) 缺少说明文案")
            }
        }
    }

    // MARK: Bundle probe

    @Test func safariBundleStep_readsTheEmbeddedAppex() {
        // The two halves ship differently: Safari's extension is compiled into
        // Contents/PlugIns, Chromium's is a folder handed to the browser.
        // Probing the Chromium folder here reported a failure for a browser
        // that was never involved.
        let state = BrowserExtensionInstallFlow.bundleState(
            for: .safari,
            chromiumExtensionFolder: { nil },
            safariExtensionBundle: { URL(fileURLWithPath: "/tmp/ImageGallerySafariExtension.appex") }
        )
        #expect(state == .done(Copy.Import.settingsBrowserInstallBundleReady))
    }

    @Test func safariBundleStep_failsWithItsOwnReason() {
        // A missing appex must not borrow the Chromium wording: "this build has
        // no Chromium extension files" would send someone looking in the wrong
        // place.
        let state = BrowserExtensionInstallFlow.bundleState(
            for: .safari,
            chromiumExtensionFolder: { URL(fileURLWithPath: "/tmp/Chrome") },
            safariExtensionBundle: { nil }
        )
        #expect(state == .failed(Copy.Import.settingsBrowserInstallMissingSafariExtension))
    }

    @Test func chromiumBundleStep_readsTheExtensionFolder() {
        let state = BrowserExtensionInstallFlow.bundleState(
            for: .chromium(makeChromiumBrowser()),
            chromiumExtensionFolder: { nil },
            safariExtensionBundle: { URL(fileURLWithPath: "/tmp/ImageGallerySafariExtension.appex") }
        )
        #expect(state == .failed(Copy.Import.settingsBrowserInstallMissingExtension))
    }

    // MARK: Load step

    @Test func loadStep_namesTheFolderThePickerNeeds() async {
        // "Paste the copied path" is ambiguous at the exact moment it matters:
        // the browser's picker needs the parent path plus the folder name, or
        // the person lands inside the folder with nothing selectable.
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller(),
            chromiumExtensionFolder: { URL(fileURLWithPath: "/tmp/Resources/Chrome") }
        )
        await flow.refresh()
        let state = flow.steps.first { $0.kind == .loadExtension }?.state
        guard case .needsUser(let detail) = state else {
            Issue.record("加载步骤应当等待用户操作，实际为 \(String(describing: state))")
            return
        }
        #expect(detail.contains("Chrome"))
        #expect(!detail.contains("%@"), "占位符没有被替换：\(detail)")
    }

    @Test func restartHint_onlyAppearsAfterAWrite() async {
        // An already-registered host is not news on the next visit; repeating
        // the hint there would nag about a setup that works.
        let flow = BrowserExtensionInstallFlow(
            target: .chromium(makeChromiumBrowser()),
            integration: BrowserExtensionIntegration(),
            hostInstaller: makeInstaller()
        )
        await flow.refresh()
        #expect(flow.restartHint == nil)
    }
}
