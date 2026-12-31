//
//  BrowserExtensionIntegration.swift
//  ImageGallery
//
//  Settings-facing control for the browser halves of web image import.
//
//  The app can only automate so much here, and the split is worth stating once
//  so no future change quietly promises more:
//
//  * Safari ships the extension inside this bundle (`Contents/PlugIns`), so it
//    is already installed. Apple still requires the person to switch it on, and
//    the only supported shortcut is handing them straight to the Safari
//    extension pane. `SFSafariExtensionManager` tells us the real state, so the
//    settings row reports what Safari reports instead of guessing.
//  * Chromium browsers refuse to install an extension on behalf of another
//    process. What this app can do is hand over a ready-to-load folder and open
//    the browser's own extension page; loading it stays a single click by the
//    person in front of the browser.
//

import AppKit
import Foundation
import Observation
import os
import SafariServices

// MARK: - Safari

/// What Safari reports for the bundled web extension.
///
/// `unknown` deliberately merges "the query has not finished" with "the query
/// failed": the row renders the same non-committal copy for both, and claiming
/// either `enabled` or `disabled` without an answer would be a lie the person
/// cannot see through.
enum SafariExtensionEnablement: String, Hashable, Sendable {
    case unknown
    case disabled
    case enabled

    init(isEnabled: Bool?) {
        guard let isEnabled else {
            self = .unknown
            return
        }
        self = isEnabled ? .enabled : .disabled
    }

    var isEnabled: Bool { self == .enabled }
}

// MARK: - Chromium

/// A Chromium-family browser that can load the bundled web extension through
/// its own "load unpacked" flow.
struct ChromiumBrowser: Identifiable, Hashable, Sendable {
    /// Bundle identifier, which stays stable across app versions and is
    /// therefore the identity the settings list uses.
    let id: String
    let displayName: String
    let applicationURL: URL

    /// Shown in this order. Only browsers that honour `chrome://extensions`
    /// are listed: pointing someone at an extension page their browser cannot
    /// render is worse than omitting the browser.
    static let candidateBundleIdentifiers: [String] = [
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "com.brave.Browser",
        "com.google.Chrome.beta",
        "com.google.Chrome.canary",
        "com.vivaldi.Vivaldi",
        "org.chromium.Chromium"
    ]

    /// Brand names are not translated, so they live in one table instead of
    /// flowing through the string catalog.
    static let displayNames: [String: String] = [
        "com.google.Chrome": "Google Chrome",
        "com.microsoft.edgemac": "Microsoft Edge",
        "com.brave.Browser": "Brave",
        "com.google.Chrome.beta": "Google Chrome Beta",
        "com.google.Chrome.canary": "Google Chrome Canary",
        "com.vivaldi.Vivaldi": "Vivaldi",
        "org.chromium.Chromium": "Chromium"
    ]

    /// Where the browser keeps its data under `~/Library/Application Support`.
    /// Chromium reads native-messaging host manifests from a folder inside this
    /// directory, so the installer needs the exact spelling. Kept in lockstep
    /// with `BROWSER_DIRECTORIES` in `scripts/install-chrome-native-host.py`.
    static let applicationSupportPaths: [String: String] = [
        "com.google.Chrome": "Google/Chrome",
        "com.microsoft.edgemac": "Microsoft Edge",
        "com.brave.Browser": "BraveSoftware/Brave-Browser",
        "com.google.Chrome.beta": "Google/Chrome Beta",
        "com.google.Chrome.canary": "Google/Chrome Canary",
        "com.vivaldi.Vivaldi": "Vivaldi",
        "org.chromium.Chromium": "Chromium"
    ]

    /// The real home directory, not the sandbox container.
    ///
    /// Inside a sandbox `NSHomeDirectory()` and
    /// `FileManager.urls(for:in:)` both point at
    /// `~/Library/Containers/<bundle-id>/Data`, which is not where a browser
    /// reads its host manifests. Only the path is built here — it is handed to
    /// an open panel, which runs outside the sandbox, and never read directly.
    static var realHomeDirectory: URL {
        if let entry = getpwuid(getuid()), let directory = entry.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: directory), isDirectory: true)
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    /// `~/Library/Application Support/<vendor>` for this browser.
    var applicationSupportRoot: URL {
        let relative = Self.applicationSupportPaths[id] ?? id
        return Self.realHomeDirectory
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(relative, isDirectory: true)
    }

    /// The browser's own extension page.
    ///
    /// Each fork answers to its own internal scheme; Chromium's is the only one
    /// that is guaranteed to exist elsewhere, so a fork that is not listed here
    /// still gets a URL rather than nothing. Passing a URL the browser does not
    /// recognise opens a blank tab instead of the page the person needs.
    var extensionManagerURL: String {
        switch id {
        case "com.microsoft.edgemac": "edge://extensions/"
        case "com.brave.Browser": "brave://extensions/"
        case "com.vivaldi.Vivaldi": "vivaldi://extensions/"
        default: "chrome://extensions/"
        }
    }

    /// Resolves the candidates that are actually installed.
    ///
    /// The lookup is injected so the ordering and the name mapping can be
    /// verified without any browser being installed on the test machine.
    @MainActor
    static func installed(
        resolve: (String) -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
    ) -> [ChromiumBrowser] {
        candidateBundleIdentifiers.compactMap { identifier in
            guard let applicationURL = resolve(identifier) else { return nil }
            return ChromiumBrowser(
                id: identifier,
                displayName: displayNames[identifier] ?? identifier,
                applicationURL: applicationURL
            )
        }
    }
}

// MARK: - Integration

/// Window-scoped owner for browser-extension work. The settings view sends
/// intents and renders state; app launches, pasteboard writes and Safari
/// Services calls stay here so the row views stay declarative.
@MainActor
@Observable
final class BrowserExtensionIntegration {
    /// Must match the extension target's bundle identifier. Both halves are
    /// signed together, so a mismatch is a build-time mistake rather than a
    /// runtime condition worth recovering from.
    static let safariExtensionIdentifier = "com.iridescent.ImageGallery.WebCollectionExtension"

    /// One-line feedback for the row that produced it. Kept next to the
    /// controls instead of in an alert: copying a path or opening a browser
    /// never justifies interrupting the settings window.
    struct Notice: Identifiable, Hashable {
        enum Kind { case confirmation, warning }

        let id = UUID()
        let text: String
        let kind: Kind

        var isWarning: Bool { kind == .warning }
    }

    private(set) var safariEnablement: SafariExtensionEnablement = .unknown
    private(set) var chromiumBrowsers: [ChromiumBrowser] = []
    private(set) var notice: Notice?
    @ObservationIgnored private var safariQueryGeneration = 0
    @ObservationIgnored private let safariStateQuery: @MainActor () async -> Bool?

    init(safariStateQuery: @escaping @MainActor () async -> Bool? = BrowserExtensionIntegration.querySafariState) {
        self.safariStateQuery = safariStateQuery
    }

    /// The folder the Chromium "load unpacked" step points at. Resolved from
    /// the app bundle so a distributed build hands over a real, signed copy
    /// instead of a path inside the source checkout.
    static var chromiumExtensionFolder: URL? {
        guard let resources = Bundle.main.resourceURL else { return nil }
        let folder = resources.appendingPathComponent("Chrome", isDirectory: true)
        let manifest = folder.appendingPathComponent("manifest.json")
        return FileManager.default.fileExists(atPath: manifest.path) ? folder : nil
    }

    var hasChromiumExtensionFolder: Bool { Self.chromiumExtensionFolder != nil }

    /// The Safari app extension embedded in this bundle.
    ///
    /// The two halves ship very differently: the Chromium folder is copied out
    /// and loaded by the browser, while the Safari half is compiled into
    /// `Contents/PlugIns` and needs no install step at all. Checking the
    /// Chromium folder for the Safari target — which the flow used to do —
    /// reported "extension missing" for a browser that was never involved.
    ///
    /// Matches on bundle identifier rather than on the file name so a renamed
    /// product still resolves.
    static var safariExtensionBundleURL: URL? {
        safariExtensionBundleURL(in: Bundle.main.builtInPlugInsURL)
    }

    static func safariExtensionBundleURL(in pluginsDirectory: URL?) -> URL? {
        guard let pluginsDirectory,
              let contents = try? FileManager.default.contentsOfDirectory(
                  at: pluginsDirectory,
                  includingPropertiesForKeys: nil,
                  options: [.skipsHiddenFiles]
              ) else {
            return nil
        }
        return contents.first { url in
            url.pathExtension == "appex"
                && Bundle(url: url)?.bundleIdentifier == safariExtensionIdentifier
        }
    }

    // MARK: Refresh

    /// Re-reads everything the page displays. Called when the page appears and
    /// again whenever the app becomes active, because the usual sequence is
    /// "leave for Safari, switch the extension on, come back".
    func refresh() async {
        chromiumBrowsers = ChromiumBrowser.installed()
        await refreshSafariEnablement()
    }

    func refreshSafariEnablement() async {
        safariQueryGeneration += 1
        let generation = safariQueryGeneration
        let isEnabled = await safariStateQuery()
        guard generation == safariQueryGeneration else { return }
        safariEnablement = SafariExtensionEnablement(isEnabled: isEnabled)
    }

    private static func querySafariState() async -> Bool? {
        let identifier = Self.safariExtensionIdentifier
        // Only the Bool crosses the continuation: `SFSafariExtensionState` and
        // `any Error` are not Sendable, and the page needs neither.
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool?, Never>) in
            SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: identifier) { state, error in
                if let error {
                    Logger.app.error(
                        "SFSafariExtensionManager 查询失败: \(error.localizedDescription, privacy: .private)"
                    )
                }
                continuation.resume(returning: state?.isEnabled)
            }
        }
    }

    // MARK: Safari actions

    /// Opens the Safari extension pane with this extension selected. Safari
    /// decides whether the pane is shown as a sheet or a preference tab; the
    /// app never toggles the switch itself.
    func revealSafariExtensionSettings() async {
        let identifier = Self.safariExtensionIdentifier
        let didOpen = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSafariApplication.showPreferencesForExtension(withIdentifier: identifier) { error in
                if let error {
                    Logger.app.error(
                        "打开 Safari 扩展设置失败: \(error.localizedDescription, privacy: .private)"
                    )
                }
                continuation.resume(returning: error == nil)
            }
        }
        if didOpen {
            clearNotice()
        } else {
            showNotice(Copy.Import.settingsBrowserSafariOpenFailed, kind: .warning)
        }
    }

    // MARK: Chromium actions

    /// Opens the browser's extension manager. Chromium browsers accept their
    /// internal URL as a launch argument and hand it to the running instance,
    /// which is the only way to reach an internal page from here: the scheme is
    /// not registered with Launch Services.
    func openExtensionManager(for browser: ChromiumBrowser) async {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.arguments = [browser.extensionManagerURL]
        let didOpen = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            NSWorkspace.shared.openApplication(
                at: browser.applicationURL,
                configuration: configuration
            ) { _, error in
                if let error {
                    Logger.app.error(
                        "打开 \(browser.displayName, privacy: .private) 扩展页失败: \(error.localizedDescription, privacy: .private)"
                    )
                }
                continuation.resume(returning: error == nil)
            }
        }
        if didOpen {
            clearNotice()
        } else {
            showNotice(Copy.Import.settingsBrowserChromiumOpenFailed, kind: .warning)
        }
    }

    /// The folder the browser's own picker must be pointed at, via its parent.
    ///
    /// Chromium's "Load unpacked" panel is an `NSOpenPanel` in directory mode,
    /// and a pasted directory path navigates *into* that directory: the panel
    /// then shows `manifest.json`, `background.js`, … with nothing selected and
    /// the confirm button disabled. The folder the person needs is therefore the
    /// one thing they cannot click — the same trap as pointing our own grant
    /// panel at the folder instead of its parent. Copying the parent leaves the
    /// folder visible and one click away.
    static func handoffDirectory(for extensionFolder: URL) -> URL {
        extensionFolder.deletingLastPathComponent()
    }

    func copyExtensionFolderPath() {
        guard let folder = Self.chromiumExtensionFolder else {
            showNotice(Copy.Import.settingsBrowserChromiumMissingFolder, kind: .warning)
            return
        }
        let directory = Self.handoffDirectory(for: folder)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(directory.path, forType: .string)
        showNotice(
            String(format: Copy.Import.settingsBrowserChromiumPathCopied, folder.lastPathComponent),
            kind: .confirmation
        )
    }

    /// Selects the folder in Finder so it can be dragged straight into the
    /// browser's "load unpacked" panel.
    func revealExtensionFolder() {
        guard let folder = Self.chromiumExtensionFolder else {
            showNotice(Copy.Import.settingsBrowserChromiumMissingFolder, kind: .warning)
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
        clearNotice()
    }

    // MARK: Notice

    private func showNotice(_ text: String, kind: Notice.Kind) {
        notice = Notice(text: text, kind: kind)
    }

    func clearNotice() {
        notice = nil
    }
}
