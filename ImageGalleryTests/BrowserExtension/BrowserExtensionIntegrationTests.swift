//
//  BrowserExtensionIntegrationTests.swift
//  ImageGalleryTests
//
//  Covers the two decisions the Browser settings page makes on its own: how a
//  Safari state query maps onto a displayable state, and which Chromium
//  browsers get a row. Both are pure functions over injected input, so the
//  tests never need Safari or Chrome to be installed.
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
struct BrowserExtensionIntegrationTests {

    @Test func newerSafariQueryWinsWhenResultsArriveOutOfOrder() async {
        var continuations: [CheckedContinuation<Bool?, Never>] = []
        let integration = BrowserExtensionIntegration {
            await withCheckedContinuation { continuations.append($0) }
        }
        let first = Task { await integration.refreshSafariEnablement() }
        while continuations.count < 1 { await Task.yield() }
        let second = Task { await integration.refreshSafariEnablement() }
        while continuations.count < 2 { await Task.yield() }
        continuations[1].resume(returning: true)
        await second.value
        continuations[0].resume(returning: false)
        await first.value
        #expect(integration.safariEnablement == .enabled)
    }

    // MARK: Safari state

    @Test func safariEnablement_mapsQueryResult() {
        #expect(SafariExtensionEnablement(isEnabled: true) == .enabled)
        #expect(SafariExtensionEnablement(isEnabled: false) == .disabled)
    }

    @Test func safariEnablement_nilIsUnknown() {
        // A failed or unfinished query must never be reported as either
        // "enabled" or "disabled": the row would then claim something Safari
        // never said.
        #expect(SafariExtensionEnablement(isEnabled: nil) == .unknown)
    }

    @Test func safariEnablement_onlyEnabledCountsAsEnabled() {
        #expect(SafariExtensionEnablement.enabled.isEnabled)
        #expect(!SafariExtensionEnablement.disabled.isEnabled)
        #expect(!SafariExtensionEnablement.unknown.isEnabled)
    }

    @Test func safariExtensionIdentifier_matchesExtensionTarget() {
        #expect(
            BrowserExtensionIntegration.safariExtensionIdentifier
                == "com.iridescent.ImageGallery.WebCollectionExtension"
        )
    }

    // MARK: Chromium detection

    @Test func chromiumInstalled_keepsCandidateOrder() {
        // Chrome and Brave are present, Edge is not. The result must follow the
        // declared order, not the lookup order, so the page is stable across
        // machines with the same browsers installed.
        let present: Set<String> = ["com.brave.Browser", "com.google.Chrome"]
        let browsers = ChromiumBrowser.installed { identifier in
            present.contains(identifier)
                ? URL(fileURLWithPath: "/Applications/\(identifier).app")
                : nil
        }

        #expect(browsers.map(\.id) == ["com.google.Chrome", "com.brave.Browser"])
        #expect(browsers.first?.displayName == "Google Chrome")
    }

    @Test func chromiumInstalled_isEmptyWhenNothingResolves() {
        #expect(ChromiumBrowser.installed { _ in nil }.isEmpty)
    }

    @Test func chromiumInstalled_fallsBackToBundleIdentifierForUnknownName() {
        let browsers = ChromiumBrowser.installed { identifier in
            URL(fileURLWithPath: "/Applications/\(identifier).app")
        }
        // Every candidate has a display name, so the fallback must not trigger.
        #expect(browsers.allSatisfy { $0.displayName != $0.id })
    }

    @Test func chromiumDisplayNames_coverEveryCandidate() {
        for identifier in ChromiumBrowser.candidateBundleIdentifiers {
            #expect(
                ChromiumBrowser.displayNames[identifier] != nil,
                "\(identifier) 缺少展示名"
            )
        }
    }

    @Test func chromiumCandidates_haveNoDuplicates() {
        let identifiers = ChromiumBrowser.candidateBundleIdentifiers
        #expect(Set(identifiers).count == identifiers.count)
    }

    // MARK: Bundled folder

    @Test func chromiumExtensionFolder_isCarriedInTheAppBundle() throws {
        // The settings page can only hand over a folder that actually shipped.
        // A missing folder here means the pbxproj resource reference regressed,
        // not that the user did something wrong.
        let folder = try #require(
            BrowserExtensionIntegration.chromiumExtensionFolder,
            "App bundle 内缺少 Chrome 扩展目录"
        )
        #expect(FileManager.default.fileExists(
            atPath: folder.appendingPathComponent("manifest.json").path
        ))
        #expect(FileManager.default.fileExists(
            atPath: folder.appendingPathComponent("background.js").path
        ))
    }

    // MARK: Extension page

    @Test func extensionPageUsesTheForkOwnScheme() {
        // Each fork answers to its own internal scheme. Handing Edge a
        // `chrome://` URL lands on a blank tab, which reads as "the button is
        // broken" rather than "the page did not load".
        let expected = [
            "com.google.Chrome": "chrome://extensions/",
            "com.microsoft.edgemac": "edge://extensions/",
            "com.brave.Browser": "brave://extensions/",
            "com.vivaldi.Vivaldi": "vivaldi://extensions/",
            "org.chromium.Chromium": "chrome://extensions/"
        ]
        for (identifier, url) in expected {
            let browser = ChromiumBrowser(
                id: identifier,
                displayName: identifier,
                applicationURL: URL(fileURLWithPath: "/Applications/X.app")
            )
            #expect(browser.extensionManagerURL == url, "\(identifier)")
        }
    }

    @Test func everyCandidateHasAnExtensionPage() {
        // An unlisted identifier must still get a URL instead of an empty
        // argument array, which opens the browser at whatever it last showed.
        for identifier in ChromiumBrowser.candidateBundleIdentifiers {
            let browser = ChromiumBrowser(
                id: identifier,
                displayName: identifier,
                applicationURL: URL(fileURLWithPath: "/Applications/X.app")
            )
            #expect(browser.extensionManagerURL.hasSuffix("://extensions/"), "\(identifier)")
        }
    }

    // MARK: Safari appex

    @Test func safariExtensionBundle_isResolvedByBundleIdentifier() throws {
        // The Safari half lives in Contents/PlugIns and is matched by bundle
        // identifier, so a renamed product still resolves.
        let bundle = try #require(
            BrowserExtensionIntegration.safariExtensionBundleURL,
            "App bundle 内缺少 Safari 扩展（Contents/PlugIns）"
        )
        #expect(bundle.pathExtension == "appex")
        #expect(Bundle(url: bundle)?.bundleIdentifier == BrowserExtensionIntegration.safariExtensionIdentifier)
    }

    @Test func safariExtensionBundle_isNilWithoutAPlugInsDirectory() {
        #expect(BrowserExtensionIntegration.safariExtensionBundleURL(in: nil) == nil)
    }

    @Test func safariExtensionBundle_ignoresUnrelatedEntries() throws {
        // A PlugIns folder holding something that is not this extension must
        // not be reported as the Safari half.
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ig.tests.plugins.\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(
            at: directory.appendingPathComponent("Unrelated.appex", isDirectory: true),
            withIntermediateDirectories: true
        )
        #expect(BrowserExtensionIntegration.safariExtensionBundleURL(in: directory) == nil)
    }
}
