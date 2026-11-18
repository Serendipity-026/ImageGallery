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

    @Test func extensionIdentifier_matchesChromiumDerivation() {
        // Reference value computed independently with the same rule Chromium
        // uses: SHA-256 of the absolute path, first 32 hex digits, nibbles
        // 0-f mapped onto a-p.
        let folder = URL(fileURLWithPath: "/Applications/ImageGallery.app/Contents/Resources/Chrome")
        #expect(
            ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
                == "obafbchnhpemajagdhgnehlnfclfkbbn"
        )
    }

    @Test func extensionIdentifier_isStableForTheSamePath() {
        let folder = URL(fileURLWithPath: "/tmp/Chrome")
        let first = ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
        let second = ChromiumHostManifest.extensionIdentifier(extensionFolder: folder)
        #expect(first == second)
        #expect(first.count == 32)
        #expect(first.allSatisfy { ("a"..."p").contains($0) })
    }

    @Test func extensionIdentifier_changesWithThePath() {
        // Chromium derives the ID from the folder, so a moved checkout really
        // does get a new ID. The manifest has to follow the folder it ships in.
        let first = ChromiumHostManifest.extensionIdentifier(
            extensionFolder: URL(fileURLWithPath: "/tmp/a/Chrome")
        )
        let second = ChromiumHostManifest.extensionIdentifier(
            extensionFolder: URL(fileURLWithPath: "/tmp/b/Chrome")
        )
        #expect(first != second)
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
            extensionIdentifier: "abcdefghijklmnopabcdefghijklmnop"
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

    @Test func manifest_onlyAllowsTheSingleCallingExtension() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/tmp/host",
            extensionIdentifier: "abcdefghijklmnopabcdefghijklmnop"
        )
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let origins = try #require(object["allowed_origins"] as? [String])
        // Wildcards or a bare origin would let any extension on the machine
        // drive the host; the list must stay exactly one fully-qualified URL.
        #expect(origins.count == 1)
        #expect(origins.allSatisfy { $0.hasPrefix("chrome-extension://") && $0.hasSuffix("/") })
    }

    // MARK: Manifest drift

    @Test func hostPath_roundTripsTheRecordedExecutable() throws {
        let data = try ChromiumHostManifest.json(
            hostName: "com.example.Host",
            hostExecutablePath: "/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost",
            extensionIdentifier: "abcdefghijklmnopabcdefghijklmnop"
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
            extensionIdentifier: "abcdefghijklmnopabcdefghijklmnop"
        )
        let moved = "/Users/someone/Desktop/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"
        #expect(ChromiumHostManifest.hostPath(in: original) != moved)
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
