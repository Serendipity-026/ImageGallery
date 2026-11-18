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
        let pattern = #"const nativeHost = "([^"]+)";"#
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

    /// Reproduces Chromium's unpacked-extension ID: SHA-256 of the absolute
    /// folder path, first 32 hex digits, every nibble mapped 0-f onto a-p.
    static func extensionIdentifier(extensionFolder: URL) -> String {
        let digest = SHA256.hash(data: Data(extensionFolder.path.utf8))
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
        extensionIdentifier: String
    ) throws -> Data {
        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Hands ImageGallery web image collection requests from the browser extension to the ImageGallery app.",
            "path": hostExecutablePath,
            "type": "stdio",
            "allowed_origins": ["chrome-extension://\(extensionIdentifier)/"]
        ]
        return try JSONSerialization.data(
            withJSONObject: manifest,
            options: [.prettyPrinted, .sortedKeys]
        )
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
}

// MARK: - Installer

/// Owns the one thing the app is allowed to do about the Chromium host: write
/// its manifest into a folder the person has granted access to.
@MainActor
@Observable
final class ChromiumHostInstaller {
    enum State: Hashable {
        /// The app bundle is missing the host binary or the extension folder,
        /// so there is nothing to register.
        case unavailable(reason: String)
        case notInstalled
        case installed(manifestPath: String)
        /// A manifest exists but points at a copy of the app that has since
        /// moved or been replaced. Chromium keeps the stale path verbatim and
        /// the host silently fails to start, so this is not "installed".
        case outdated(manifestPath: String)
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
                // existence alone would report a host that cannot start.
                return ChromiumHostManifest.hostPath(in: data) == hostURL.path
                    ? .installed(manifestPath: url.path)
                    : .outdated(manifestPath: url.path)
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
            extensionIdentifier: ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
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
        // never reads, while still looking installed. Reject it and let the
        // person pick again; the panel already opens on the right folder.
        if root.lastPathComponent != browser.applicationSupportRoot.lastPathComponent {
            throw InstallError(message: String(
                format: Copy.settingsBrowserInstallWrongFolder,
                browser.applicationSupportRoot.lastPathComponent
            ))
        }

        let directory = root.appendingPathComponent("NativeMessagingHosts", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let destination = directory.appendingPathComponent("\(hostName).json", isDirectory: false)
        try payload.write(to: destination, options: .atomic)
        return destination
    }

    // MARK: Grant panel

    /// Points the panel at the browser's own data folder so the person only has
    /// to confirm the already-highlighted location instead of navigating to a
    /// hidden directory themselves.
    private func requestVendorRoot(for browser: ChromiumBrowser) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = Copy.settingsBrowserInstallGrantAction
        panel.message = String(
            format: Copy.settingsBrowserInstallGrantMessage,
            browser.displayName
        )
        // No existence check first: inside the sandbox that probe is denied and
        // would silently fall back to a parent folder. The panel resolves the
        // path outside the sandbox and lands on the nearest existing ancestor
        // if the browser has never been launched.
        panel.directoryURL = browser.applicationSupportRoot
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }
}
