//
//  ChromiumHostInstaller.swift
//  ImageGallery
//
//  Registers the Chromium native-messaging host manifest.
//
//  Chromium only starts a native host whose manifest sits in a per-browser
//  folder under `~/Library/Application Support/`, and a sandboxed app cannot
//  write there on its own. The sandbox does allow writing to a folder the
//  person picked in an open panel, so installation is: ask once, write the
//  manifest, keep a security-scoped bookmark, and reuse that grant afterwards.
//  That single grant is the only manual step this half can ever remove, and it
//  is why the flow offers "install" instead of claiming to be invisible.
//

import AppKit
import CryptoKit
import Foundation
import os

// MARK: - Manifest

/// Pure manifest derivation, split from the installer so the ID rule and the
/// JSON shape can be checked without a browser, a panel, or a file system.
enum ChromiumHostManifest {
    /// Reads the host name out of the extension's own background script — the
    /// same constant `scripts/install-chrome-native-host.py` reads — so the
    /// extension, the host and this installer cannot drift apart.
    ///
    /// Uses `range(of:options:.regularExpression)` rather than a bare-slash
    /// regex literal: the literal form needs `-enable-bare-slash-regex`, which
    /// only Xcode supplies by default, and this file is also compiled by plain
    /// `swiftc` in the verification harness.
    static func hostName(backgroundScript: URL) -> String? {
        guard let source = try? String(contentsOf: backgroundScript, encoding: .utf8) else {
            return nil
        }
        let pattern = #"const chromiumNativeHost = "([^"]+)";"#
        guard let match = source.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        let literal = source[match]
        guard let opening = literal.firstIndex(of: "\""),
              let closing = literal.lastIndex(of: "\""),
              opening < closing else {
            return nil
        }
        return String(literal[literal.index(after: opening)..<closing])
    }

    /// Chromium's extension ID: SHA-256, first 32 hex digits, every nibble
    /// mapped 0-f onto a-p so an ID can never read as an IP address.
    ///
    /// The input differs by case, and that is the point. An unpacked extension
    /// with no `key` is identified by its absolute path, so moving the app —
    /// every rebuild into a new DerivedData folder, every drag to a new
    /// location — yields a new ID and silently invalidates the
    /// `allowed_origins` we already registered. The bundled manifest therefore
    /// pins a public key, and the ID is derived from that key instead: it
    /// follows the extension, not its address on disk.
    static func extensionIdentifier(extensionFolder: URL) -> String {
        if let key = pinnedKey(inExtensionFolder: extensionFolder),
           let der = Data(base64Encoded: key) {
            return chromeIdentifier(for: der)
        }
        return chromeIdentifier(for: Data(extensionFolder.path.utf8))
    }

    /// The Chrome Web Store identity, when it is not the one the bundled key
    /// derives.
    ///
    /// Leave `nil` until the listing exists. A store build keeps the `key`
    /// shipped in the package, so the two identities are normally the same
    /// string and this stays empty. Fill it in only when the item's dashboard
    /// shows a different ID: a host that admits just the local identity answers
    /// `hostForbidden` to every store install, which looks exactly like a
    /// working registration from the outside.
    ///
    /// `scripts/install-chrome-native-host.py` carries the same value, and a
    /// contract test fails when the two drift.
    static let storeIdentifier: String? = nil

    /// Every extension identity the host manifest has to admit.
    ///
    /// One identity comes from the extension folder, the other from the store.
    /// They have to live in a single manifest because Chromium keeps one host
    /// registration per browser: the store build and an unpacked build of the
    /// same extension can be installed side by side, and both must reach the
    /// host. Listing both keeps either one working.
    static func acceptedIdentifiers(
        extensionFolder: URL,
        storeIdentifier: String? = ChromiumHostManifest.storeIdentifier
    ) -> [String] {
        var identifiers = [extensionIdentifier(extensionFolder: extensionFolder)]
        if let storeIdentifier, !storeIdentifier.isEmpty, !identifiers.contains(storeIdentifier) {
            identifiers.append(storeIdentifier)
        }
        return identifiers
    }

    /// Reads the `key` field from the extension's own manifest.
    ///
    /// Read rather than hard-coded so the ID always matches whatever the
    /// browser loads — the same rule this installer applies to the host name.
    static func pinnedKey(inExtensionFolder folder: URL) -> String? {
        let url = folder.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let key = object["key"] as? String,
              !key.isEmpty else {
            return nil
        }
        return key
    }

    /// True when the ID comes from the pinned key rather than the install path,
    /// which is what makes it survive an app move.
    static func hasPinnedIdentity(extensionFolder: URL) -> Bool {
        pinnedKey(inExtensionFolder: extensionFolder) != nil
    }

    private static func chromeIdentifier(for data: Data) -> String {
        let digest = SHA256.hash(data: data)
        let hex = digest.map { String(format: "%02x", $0) }.joined().prefix(32)
        let mapped = hex.compactMap { character -> Character? in
            guard let digit = character.hexDigitValue else { return nil }
            return Character(UnicodeScalar(UInt8(97 + digit)))
        }
        return String(mapped)
    }

    static func json(
        hostName: String,
        hostExecutablePath: String,
        extensionIdentifiers: [String]
    ) throws -> Data {
        // Enumerated, never wildcarded: an origin list that admits "any
        // extension" would let anything on the machine drive the host. Every
        // entry stays a fully-qualified `chrome-extension://<id>/` URL.
        let origins = extensionIdentifiers
            .filter { !$0.isEmpty }
            .map { "chrome-extension://\($0)/" }
        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Hands ImageGallery web image collection requests from the browser extension to the ImageGallery app.",
            "path": hostExecutablePath,
            "type": "stdio",
            "allowed_origins": origins
        ]
        return try JSONSerialization.data(
            withJSONObject: manifest,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    /// True when a manifest already admits every identity the extension can
    /// appear under.
    ///
    /// Extra origins are ignored: they only ever name extensions this app
    /// registered. A missing one is the case that has to be caught, because the
    /// browser answers `hostForbidden` to whichever build is not listed while
    /// the registration still looks healthy from the outside.
    static func admits(_ data: Data, identifiers: [String]) -> Bool {
        guard !identifiers.isEmpty else { return false }
        let admitted = originIdentifiers(in: data)
        return identifiers.allSatisfy(admitted.contains)
    }

    /// The host path a manifest currently points at, so a manifest written by a
    /// copy of the app that has since moved can be detected instead of counted
    /// as installed. Chromium stores this path verbatim and never repairs it.
    static func hostPath(in data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return object["path"] as? String
    }

    /// Every extension ID a manifest admits.
    ///
    /// Read back for the same reason as `hostPath`: a manifest that admits a
    /// different extension is present and valid, yet the browser answers
    /// `hostForbidden` on every send. Existence alone cannot tell those apart.
    /// Malformed entries are dropped rather than repaired — a hand-edited
    /// manifest must not resolve into a plausible-looking ID.
    static func originIdentifiers(in data: Data) -> [String] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let origins = object["allowed_origins"] as? [String] else {
            return []
        }
        let prefix = "chrome-extension://"
        return origins.compactMap { origin in
            guard origin.hasPrefix(prefix) else { return nil }
            let rest = origin.dropFirst(prefix.count)
            let identifier = rest.hasSuffix("/") ? String(rest.dropLast()) : String(rest)
            return identifier.isEmpty ? nil : identifier
        }
    }
}

// MARK: - Installer

/// Owns the one thing the app is allowed to do about the Chromium host: write
/// its manifest into a folder the person has granted access to.
@MainActor
@Observable
final class ChromiumHostInstaller {
    /// Why a present manifest is no longer usable. The two causes need
    /// different instructions: a moved app only needs re-registering, while a
    /// changed extension identity also needs the person to reload the extension
    /// in the browser so it starts reporting the new ID.
    enum OutdatedReason: Hashable {
        case hostPathMoved
        case extensionIdentityChanged
    }

    enum State: Hashable {
        /// The app bundle is missing the host binary or the extension folder,
        /// so there is nothing to register.
        case unavailable(reason: String)
        case notInstalled
        case installed(manifestPath: String)
        /// A manifest exists but no longer describes this app or this
        /// extension. Chromium keeps both values verbatim and the host then
        /// silently fails to start, so this is not "installed".
        case outdated(manifestPath: String, reason: OutdatedReason)
        /// A grant exists but no longer resolves; the person has to pick the
        /// folder again. Usually means the browser was reinstalled or moved.
        case needsPermission
    }

    struct InstallError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Where the signed host lives inside the app bundle. Chromium stores the
    /// absolute path in the manifest, so it must stay stable across launches —
    /// the bundle path is, a build directory is not.
    static let hostExecutableRelativePath = "Contents/Helpers/ImageGalleryNativeHost"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: Bundle lookups

    static var hostExecutableURL: URL? {
        let url = Bundle.main.bundleURL.appendingPathComponent(hostExecutableRelativePath)
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }

    static func extensionFolder() -> URL? {
        BrowserExtensionIntegration.chromiumExtensionFolder
    }

    /// Host name comes from the extension source, never from a constant that
    /// could drift from what the extension actually sends to.
    static func hostName() -> String? {
        guard let folder = extensionFolder() else { return nil }
        return ChromiumHostManifest.hostName(
            backgroundScript: folder.appendingPathComponent("background.js")
        )
    }

    // MARK: State

    func state(for browser: ChromiumBrowser) -> State {
        guard Self.extensionFolder() != nil, Self.hostName() != nil else {
            return .unavailable(reason: Copy.settingsBrowserInstallMissingExtension)
        }
        guard Self.hostExecutableURL != nil else {
            return .unavailable(reason: Copy.settingsBrowserInstallMissingHost)
        }
        guard let bookmark = defaults.data(forKey: bookmarkKey(for: browser)) else {
            return .notInstalled
        }
        do {
            return try SecurityScopedBookmark.withAccess(bookmark) { root in
                let url = try manifestURL(in: root, browser: browser)
                guard let data = try? Data(contentsOf: url) else { return .notInstalled }
                guard let hostURL = Self.hostExecutableURL else {
                    return .unavailable(reason: Copy.settingsBrowserInstallMissingHost)
                }
                // A manifest that survived an app move still exists, so
                // existence alone would report a host that cannot start. The
                // extension's own identity is checked the same way: a stale ID
                // makes the browser refuse every send with `hostForbidden`.
                guard let folder = Self.extensionFolder() else {
                    return .notInstalled
                }
                if ChromiumHostManifest.hostPath(in: data) != hostURL.path {
                    return .outdated(manifestPath: url.path, reason: .hostPathMoved)
                }
                // Every identity the extension can appear under has to be
                // admitted, not just the first one: a manifest written before
                // the store identity was known admits the local build and
                // silently rejects the installed one.
                let expected = ChromiumHostManifest.acceptedIdentifiers(extensionFolder: folder)
                guard ChromiumHostManifest.admits(data, identifiers: expected) else {
                    return .outdated(manifestPath: url.path, reason: .extensionIdentityChanged)
                }
                return .installed(manifestPath: url.path)
            }
        } catch SecurityScopedBookmarkError.stale {
            return .notInstalled
        } catch {
            return .needsPermission
        }
    }

    // MARK: Install / uninstall

    /// Writes (or rewrites) the manifest. Returns the manifest URL on success.
    /// Throws `CancellationError` when the person dismisses the grant panel so
    /// the caller can report "cancelled" rather than "failed".
    @discardableResult
    func install(for browser: ChromiumBrowser) throws -> URL {
        guard let folder = Self.extensionFolder() else {
            throw InstallError(message: Copy.settingsBrowserInstallMissingExtension)
        }
        guard let hostURL = Self.hostExecutableURL else {
            throw InstallError(message: Copy.settingsBrowserInstallMissingHost)
        }
        guard let hostName = Self.hostName() else {
            throw InstallError(message: Copy.settingsBrowserInstallMissingExtension)
        }

        let payload = try ChromiumHostManifest.json(
            hostName: hostName,
            hostExecutablePath: hostURL.path,
            extensionIdentifiers: ChromiumHostManifest.acceptedIdentifiers(extensionFolder: folder)
        )

        // Reuse an existing grant before bothering the person again.
        if let bookmark = defaults.data(forKey: bookmarkKey(for: browser)) {
            do {
                return try SecurityScopedBookmark.withAccess(bookmark) { root in
                    try write(payload, hostName: hostName, root: root, browser: browser)
                }
            } catch SecurityScopedBookmarkError.stale {
                defaults.removeObject(forKey: bookmarkKey(for: browser))
            } catch {
                // Fall through to asking again: a broken grant is exactly the
                // case the manual step exists for.
            }
        }

        guard let root = requestVendorRoot(for: browser) else {
            throw CancellationError()
        }
        let didStart = root.startAccessingSecurityScopedResource()
        defer {
            if didStart { root.stopAccessingSecurityScopedResource() }
        }
        let manifestURL = try write(payload, hostName: hostName, root: root, browser: browser)
        if let bookmark = try? SecurityScopedBookmark.create(url: root) {
            defaults.set(bookmark, forKey: bookmarkKey(for: browser))
        }
        return manifestURL
    }

    func uninstall(for browser: ChromiumBrowser) throws {
        guard let bookmark = defaults.data(forKey: bookmarkKey(for: browser)) else { return }
        defer { defaults.removeObject(forKey: bookmarkKey(for: browser)) }
        try SecurityScopedBookmark.withAccess(bookmark) { root in
            let url = try manifestURL(in: root, browser: browser)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    // MARK: File system

    private func bookmarkKey(for browser: ChromiumBrowser) -> String {
        "chromiumNativeHostBookmark.\(browser.id)"
    }

    /// Chromium keeps one host folder per browser, not per profile.
    private func manifestURL(in root: URL, browser: ChromiumBrowser) throws -> URL {
        guard let hostName = Self.hostName() else {
            throw InstallError(message: Copy.settingsBrowserInstallMissingExtension)
        }
        return root
            .appendingPathComponent("NativeMessagingHosts", isDirectory: true)
            .appendingPathComponent("\(hostName).json", isDirectory: false)
    }

    private func write(
        _ payload: Data,
        hostName: String,
        root: URL,
        browser: ChromiumBrowser
    ) throws -> URL {
        // A grant on the wrong folder would produce a manifest the browser
        // never reads, while still looking installed. Compare whole paths, not
        // names: any folder called "Chrome" used to pass this check, so a
        // manifest could be written somewhere no browser ever looks.
        guard Self.isVendorRoot(root, for: browser) else {
            throw InstallError(message: String(
                format: Copy.settingsBrowserInstallWrongFolder,
                browser.applicationSupportRoot.path
            ))
        }

        let directory = root.appendingPathComponent("NativeMessagingHosts", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let destination = directory.appendingPathComponent("\(hostName).json", isDirectory: false)
        do {
            try payload.write(to: destination, options: .atomic)
        } catch {
            // The raw Cocoa error names neither the file nor the fix, and this
            // is the one write in the app that happens outside the container.
            throw InstallError(message: String(
                format: Copy.settingsBrowserInstallWriteFailed,
                destination.path
            ))
        }
        return destination
    }

    // MARK: Grant panel

    /// The panel has to open on the **parent** of the folder the person must
    /// pick, and this is the whole bug behind "the target folder cannot be
    /// selected".
    ///
    /// A directory chooser cannot select the folder it is currently displaying:
    /// with nothing selected the confirm button stays disabled, and the only
    /// rows that can be clicked are that folder's own children (`Default`,
    /// `ShaderCache`, …). Pointing the panel at `…/Google/Chrome` therefore
    /// made the one correct answer unselectable, and every answer that *was*
    /// selectable got rejected afterwards. Landing on the parent leaves the
    /// folder visible and one click away.
    static func grantPanelDirectory(for vendorRoot: URL) -> URL {
        vendorRoot.deletingLastPathComponent()
    }

    /// Whole-path comparison rather than a name comparison: `lastPathComponent`
    /// accepted any folder called "Chrome", including one the browser never
    /// reads. Symlinks are resolved first so a home directory that is itself a
    /// link does not reject the folder the person just picked correctly.
    static func isVendorRoot(_ candidate: URL, for browser: ChromiumBrowser) -> Bool {
        func canonical(_ url: URL) -> String {
            url.resolvingSymlinksInPath().standardizedFileURL.path
        }
        return canonical(candidate) == canonical(browser.applicationSupportRoot)
    }

    /// Asks for the browser's own data folder, once.
    ///
    /// Re-prompts instead of dead-ending: the panel is the only way to fix a
    /// wrong choice, so closing it on the first mistake left the person with an
    /// error and no way forward.
    private func requestVendorRoot(for browser: ChromiumBrowser) -> URL? {
        let expected = browser.applicationSupportRoot
        var rejected: String?
        while true {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            // Chrome creates `…/Google/Chrome` on its first launch. Before
            // that there is nothing to select, so "New Folder" is the only way
            // through and it must stay enabled.
            panel.canCreateDirectories = true
            // When the vendor folder does not exist the panel falls back to the
            // nearest ancestor, which is inside `~/Library` — invisible unless
            // hidden files are shown.
            panel.showsHiddenFiles = true
            panel.prompt = Copy.settingsBrowserInstallGrantAction
            panel.message = [
                String(format: Copy.settingsBrowserInstallGrantMessage, expected.lastPathComponent),
                rejected
            ]
            .compactMap { $0 }
            .joined(separator: "\n\n")
            // No existence check first: inside the sandbox that probe is denied
            // and would silently fall back to a parent folder. The panel
            // resolves the path outside the sandbox and lands on the nearest
            // existing ancestor if the browser has never been launched.
            panel.directoryURL = Self.grantPanelDirectory(for: expected)

            guard panel.runModal() == .OK, let url = panel.url else { return nil }
            if Self.isVendorRoot(url, for: browser) { return url }
            rejected = String(format: Copy.settingsBrowserInstallWrongFolder, expected.path)
        }
    }
}
