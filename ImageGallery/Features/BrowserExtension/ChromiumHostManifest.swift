//
//  ChromiumHostManifest.swift
//  ImageGallery
//
//  Pure Chromium native-messaging manifest derivation, split from the installer
//  so the ID rule and the JSON shape can be checked without a browser, a panel,
//  or a file system.
//

import Foundation
import CryptoKit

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
