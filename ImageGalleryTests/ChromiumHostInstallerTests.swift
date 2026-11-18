//
//  ChromiumHostInstallerTests.swift
//  ImageGalleryTests
//
//  Guards the three things the Chromium host registration can get wrong
//  silently: the extension ID derivation, the manifest shape, and whether the
//  host binary actually shipped inside the app bundle.
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
struct ChromiumHostInstallerTests {

    // MARK: Extension identifier

    /// The bundled extension, found through this file's real location rather
    /// than through `Bundle.main`: the test bundle carries a copy, and the
    /// point of these cases is what ships in the repository.
    private static var repositoryExtensionFolder: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("BrowserExtensions/Chrome", isDirectory: true)
    }

    @Test func extensionIdentifier_withoutAKeyFallsBackToThePath() {
        // Reference value computed independently with the same rule Chromium
        // uses: SHA-256 of the absolute path, first 32 hex digits, nibbles
        // 0-f mapped onto a-p. Kept because an extension that pins no key is
        // still identified this way, and the fallback must stay correct.
        let folder = URL(fileURLWithPath: "/Applications/ImageGallery.app/Contents/Resources/Chrome")
        #expect(
            ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
                == "obafbchnhpemajagdhgnehlnfclfkbbn"
        )
    }

    @Test func extensionIdentifier_withAKeyIgnoresTheFolder() throws {
        // The defect this replaces: the ID was the hash of the install path, so
        // every rebuild into a new DerivedData folder — or any drag of the app
        // — changed it and silently invalidated the `allowed_origins` already
        // written to each browser. The same golden value is asserted by
        // scripts/tests/test_browser_extension_contracts.py.
        let source = Self.repositoryExtensionFolder
        let first = FileManager.default.temporaryDirectory
            .appendingPathComponent("ext-\(UUID().uuidString)", isDirectory: true)
        let second = FileManager.default.temporaryDirectory
            .appendingPathComponent("ext-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.copyItem(at: source, to: first)
        try FileManager.default.copyItem(at: source, to: second)
        defer {
            try? FileManager.default.removeItem(at: first)
            try? FileManager.default.removeItem(at: second)
        }

        #expect(ChromiumHostManifest.hasPinnedIdentity(extensionFolder: first))
        let a = ChromiumHostManifest.extensionIdentifier(extensionFolder: first)
        let b = ChromiumHostManifest.extensionIdentifier(extensionFolder: second)
        #expect(a == b)
        #expect(a == "hfmapfigicjgmgaahobaiipdmlcdipfl")
    }

    @Test func extensionIdentifier_withoutAKeyStillFollowsThePath() throws {
        // The fallback has to keep working for an extension someone installed
        // from an older build: same content, different folder, different ID.
        let manifest = Data(#"{"manifest_version": 3, "name": "x", "version": "1"}"#.utf8)
        let first = FileManager.default.temporaryDirectory
            .appendingPathComponent("bare-\(UUID().uuidString)", isDirectory: true)
        let second = FileManager.default.temporaryDirectory
            .appendingPathComponent("bare-\(UUID().uuidString)", isDirectory: true)
        for folder in [first, second] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try manifest.write(to: folder.appendingPathComponent("manifest.json"))
        }
        defer {
            try? FileManager.default.removeItem(at: first)
            try? FileManager.default.removeItem(at: second)
        }

        #expect(!ChromiumHostManifest.hasPinnedIdentity(extensionFolder: first))
        #expect(
            ChromiumHostManifest.extensionIdentifier(extensionFolder: first)
                != ChromiumHostManifest.extensionIdentifier(extensionFolder: second)
        )
    }

    @Test func pinnedKey_isNilWhenTheManifestHasNone() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("nokey-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(#"{"manifest_version": 3}"#.utf8)
            .write(to: folder.appendingPathComponent("manifest.json"))
        #expect(ChromiumHostManifest.pinnedKey(inExtensionFolder: folder) == nil)
    }

    // MARK: Host name

    @Test func hostName_matchesTheOneTheExtensionSends() throws {
        let folder = try #require(ChromiumHostInstaller.extensionFolder())
        let name = try #require(
            ChromiumHostManifest.hostName(backgroundScript: folder.appendingPathComponent("background.js"))
        )
        #expect(name == "com.iridescent.ImageGallery.WebCollectionExtension")
    }

    @Test func hostName_isNilWhenTheConstantIsMissing() throws {
        let temporary = FileManager.default.temporaryDirectory
            .appendingPathComponent("bg-\(UUID().uuidString).js")
        try "const somethingElse = 1;".write(to: temporary, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: temporary) }
        #expect(ChromiumHostManifest.hostName(backgroundScript: temporary) == nil)
    }

    // MARK: Manifest

    @Test func manifest_hasTheFieldsChromiumRequires() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost",
            extensionIdentifiers: ["abcdefghijklmnopabcdefghijklmnop"]
        )
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        #expect(object["name"] as? String == "com.example.Host")
        #expect(object["type"] as? String == "stdio")
        #expect(
            object["path"] as? String
                == "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"
        )
        let origins = try #require(object["allowed_origins"] as? [String])
        #expect(origins == ["chrome-extension://abcdefghijklmnopabcdefghijklmnop/"])
    }

    @Test func manifest_admitsExactlyTheIdentitiesItIsGiven() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifiers: [
                "abcdefghijklmnopabcdefghijklmnop",
                "ponmlkjihgfedcbaponmlkjihgfedcba"
            ]
        )
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let origins = try #require(object["allowed_origins"] as? [String])
        // Wildcards or a bare origin would let any extension on the machine
        // drive the host, so the list stays enumerated and fully qualified.
        #expect(origins == [
            "chrome-extension://abcdefghijklmnopabcdefghijklmnop/",
            "chrome-extension://ponmlkjihgfedcbaponmlkjihgfedcba/"
        ])
        #expect(origins.allSatisfy { $0.hasPrefix("chrome-extension://") && $0.hasSuffix("/") })
    }

    // MARK: Manifest drift

    @Test func hostPath_roundTripsTheRecordedExecutable() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost",
            extensionIdentifiers: ["abcdefghijklmnopabcdefghijklmnop"]
        )
        #expect(
            ChromiumHostManifest.hostPath(in: data)
                == "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"
        )
    }

    @Test func hostPath_isNilWhenTheManifestIsUnreadable() {
        // A truncated or hand-edited manifest must not be mistaken for a
        // working registration; nil routes the state to `.outdated`.
        #expect(ChromiumHostManifest.hostPath(in: Data("{ not json".utf8)) == nil)
        #expect(ChromiumHostManifest.hostPath(in: Data()) == nil)
    }

    @Test func hostPath_differsAfterTheAppMoves() throws {
        // Chromium keeps the recorded path verbatim, so a moved app leaves a
        // manifest that still exists but can never launch the host.
        let original = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost",
            extensionIdentifiers: ["abcdefghijklmnopabcdefghijklmnop"]
        )
        let moved = "/Users/someone/Desktop/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"
        #expect(ChromiumHostManifest.hostPath(in: original) != moved)
    }

    @Test func originIdentifiers_readsEveryAdmittedExtension() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifiers: ["abcdefghijklmnopabcdefghijklmnop"]
        )
        #expect(
            ChromiumHostManifest.originIdentifiers(in: data)
                == ["abcdefghijklmnopabcdefghijklmnop"]
        )
    }

    @Test func originIdentifiers_skipsEntriesItCannotRead() {
        // A manifest written by hand or by another tool must not be parsed into
        // a plausible-looking ID, and one bad entry must not hide a good one.
        let raws = [
            "{}",
            #"{"allowed_origins": []}"#,
            #"{"allowed_origins": ["https://example.com/"]}"#,
            #"{"allowed_origins": ["chrome-extension://"]}"#
        ]
        for raw in raws {
            #expect(ChromiumHostManifest.originIdentifiers(in: Data(raw.utf8)).isEmpty, "\(raw)")
        }
        let mixed = #"{"allowed_origins": ["https://example.com/", "chrome-extension://abcdefghijklmnopabcdefghijklmnop/"]}"#
        #expect(
            ChromiumHostManifest.originIdentifiers(in: Data(mixed.utf8))
                == ["abcdefghijklmnopabcdefghijklmnop"]
        )
    }

    @Test func aManifestAdmitsOnlyTheExtensionItWasWrittenFor() throws {
        // Present and well-formed, yet admitting a different extension: the
        // browser answers `hostForbidden` to every send. Existence alone cannot
        // tell that apart from a working registration, which is why the state
        // check reads the admitted origins back.
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifiers: ["abcdefghijklmnopabcdefghijklmnop"]
        )
        #expect(ChromiumHostManifest.hostPath(in: data) == "/tmp/host")
        #expect(
            !ChromiumHostManifest.originIdentifiers(in: data)
                .contains("ponmlkjihgfedcbaponmlkjihgfedcba")
        )
    }

    // MARK: Accepted identities

    @Test func acceptedIdentifiers_isTheBundledKeyAloneUntilAStoreIdentityIsKnown() throws {
        let folder = try #require(ChromiumHostInstaller.extensionFolder())
        let identifiers = ChromiumHostManifest.acceptedIdentifiers(
            extensionFolder: folder,
            storeIdentifier: nil
        )
        #expect(identifiers == [ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)])
    }

    @Test func acceptedIdentifiers_appendsTheStoreIdentityOnce() throws {
        let folder = try #require(ChromiumHostInstaller.extensionFolder())
        let derived = ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
        let store = "ponmlkjihgfedcbaponmlkjihgfedcba"

        #expect(
            ChromiumHostManifest.acceptedIdentifiers(
                extensionFolder: folder,
                storeIdentifier: store
            ) == [derived, store]
        )
        // A store listing that keeps the bundled key reports the same ID; it
        // must not be admitted twice.
        #expect(
            ChromiumHostManifest.acceptedIdentifiers(
                extensionFolder: folder,
                storeIdentifier: derived
            ) == [derived]
        )
        // Empty means "not configured", not "admit an empty identity".
        #expect(
            ChromiumHostManifest.acceptedIdentifiers(
                extensionFolder: folder,
                storeIdentifier: ""
            ) == [derived]
        )
    }

    @Test func aManifestThatMissesOneIdentityIsStale() throws {
        // The case this exists for: a registration written before the store ID
        // was known admits the unpacked build and rejects the installed one.
        let local = "abcdefghijklmnopabcdefghijklmnop"
        let store = "ponmlkjihgfedcbaponmlkjihgfedcba"
        let localOnly = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifiers: [local]
        )
        #expect(ChromiumHostManifest.admits(localOnly, identifiers: [local]))
        #expect(!ChromiumHostManifest.admits(localOnly, identifiers: [local, store]))

        let both = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifiers: [local, store]
        )
        #expect(ChromiumHostManifest.admits(both, identifiers: [local, store]))
        #expect(ChromiumHostManifest.admits(both, identifiers: [store]))
        // Nothing to check must never read as "admitted".
        #expect(!ChromiumHostManifest.admits(both, identifiers: []))
    }

    // MARK: Bundle contents

    @Test func hostExecutable_isCarriedInTheAppBundle() throws {
        let url = try #require(
            ChromiumHostInstaller.hostExecutableURL,
            "App bundle 内缺少 Contents/Helpers/ImageGalleryNativeHost"
        )
        #expect(FileManager.default.isExecutableFile(atPath: url.path))
    }

    @Test func extensionFolderAndHostNameResolveTogether() throws {
        // Both halves feed one manifest; resolving only one of them would
        // produce a manifest the browser rejects at launch time.
        let folder = try #require(ChromiumHostInstaller.extensionFolder())
        #expect(FileManager.default.fileExists(
            atPath: folder.appendingPathComponent("manifest.json").path
        ))
        #expect(ChromiumHostInstaller.hostName() != nil)
    }

    // MARK: Support paths

    @Test func applicationSupportPaths_coverEveryCandidate() {
        for identifier in ChromiumBrowser.candidateBundleIdentifiers {
            #expect(
                ChromiumBrowser.applicationSupportPaths[identifier] != nil,
                "\(identifier) 缺少 Application Support 子路径"
            )
        }
    }

    @Test func realHomeDirectory_isNotTheSandboxContainer() {
        // Inside a sandbox `NSHomeDirectory()` points at the container, and a
        // manifest written there is invisible to every browser. The path built
        // here is handed to an open panel, so it must be the real one.
        let home = ChromiumBrowser.realHomeDirectory.path
        #expect(!home.contains("/Library/Containers/"))
        #expect(home.hasPrefix("/Users/") || home == "/")
    }

    @Test func applicationSupportRoot_pointsInsideLibraryApplicationSupport() {
        let browser = ChromiumBrowser(
            id: "com.google.Chrome",
            displayName: "Google Chrome",
            applicationURL: URL(fileURLWithPath: "/Applications/Google Chrome.app")
        )
        let root = browser.applicationSupportRoot
        #expect(root.lastPathComponent == "Chrome")
        #expect(root.path.hasSuffix("Library/Application Support/Google/Chrome"))
    }

    // MARK: Grant panel geometry

    @Test func grantPanel_opensOnTheParentSoTheFolderIsClickable() {
        // A directory chooser cannot select the folder it is displaying: the
        // confirm button stays disabled and only the folder's children can be
        // clicked. Opening on `…/Google/Chrome` therefore made the required
        // choice unselectable — the reported "cannot pick the target folder".
        let browser = ChromiumBrowser(
            id: "com.google.Chrome",
            displayName: "Google Chrome",
            applicationURL: URL(fileURLWithPath: "/Applications/Google Chrome.app")
        )
        let directory = ChromiumHostInstaller.grantPanelDirectory(for: browser.applicationSupportRoot)
        #expect(directory.lastPathComponent == "Google")
        #expect(directory.path.hasSuffix("Library/Application Support/Google"))
    }

    @Test func vendorRoot_acceptsOnlyTheExactPath() {
        let browser = ChromiumBrowser(
            id: "com.google.Chrome",
            displayName: "Google Chrome",
            applicationURL: URL(fileURLWithPath: "/Applications/Google Chrome.app")
        )
        #expect(ChromiumHostInstaller.isVendorRoot(browser.applicationSupportRoot, for: browser))

        // A folder with the right name in the wrong place used to pass the
        // `lastPathComponent` check and produce a manifest no browser reads.
        let decoy = URL(fileURLWithPath: "/tmp/Chrome")
        #expect(!ChromiumHostInstaller.isVendorRoot(decoy, for: browser))

        // A profile inside the right folder is not the folder.
        let profile = browser.applicationSupportRoot.appendingPathComponent("Default", isDirectory: true)
        #expect(!ChromiumHostInstaller.isVendorRoot(profile, for: browser))
    }

    @Test func handoffPath_isTheParentNotTheFolder() {
        // Pasting the folder into Chromium's picker walks the panel *into* it,
        // leaving nothing selected and the confirm button disabled — the same
        // trap as above, on the browser's side.
        let folder = URL(fileURLWithPath: "/Applications/ImageGallery.app/Contents/Resources/Chrome")
        let handoff = BrowserExtensionIntegration.handoffDirectory(for: folder)
        #expect(handoff.lastPathComponent == "Resources")
        #expect(handoff.path == "/Applications/ImageGallery.app/Contents/Resources")
    }
}
