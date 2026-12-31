//
//  AppRuntimeEnvironment+UITestSupport.swift
//  ImageGallery
//
//  UI-test overrides and fixture decoding. Kept apart from the storage and
//  defaults resolution in AppRuntimeEnvironment.swift so the launch-isolation
//  rules stay readable and the fixture payloads are isolated here.
//

import Foundation
import os

extension AppRuntimeEnvironment {
    nonisolated static func uiTestAppearanceOverride() -> AppearanceMode? {
        guard isUITesting(),
              let value = argumentValue(for: "-uitest-appearance") else { return nil }
        switch value {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    nonisolated static func uiTestReduceMotionOverride() -> Bool? {
        uiTestBooleanOverride(for: "-uitest-reduce-motion")
    }

    nonisolated static func uiTestReduceTransparencyOverride() -> Bool? {
        uiTestBooleanOverride(for: "-uitest-reduce-transparency")
    }

    nonisolated static func uiTestIncreaseContrastOverride() -> Bool? {
        uiTestBooleanOverride(for: "-uitest-increase-contrast")
    }

    nonisolated private static func uiTestBooleanOverride(for flag: String) -> Bool? {
        guard isUITesting(), let value = argumentValue(for: flag)?.lowercased() else { return nil }
        switch value {
        case "1", "true", "yes": return true
        case "0", "false", "no": return false
        default: return nil
        }
    }

    nonisolated static func uiTestConfigurationSummary() -> String {
        let root = argumentValue(for: "-uitest-storage-root") ?? "<missing>"
        let suite = argumentValue(for: "-uitest-defaults-suite") ?? "<missing>"
        return "root=\(root), suite=\(suite), rootAccepted=\(validTestStorageRoot() != nil)"
    }

    nonisolated static func shouldOpenUITestFixtureViewer() -> Bool {
        isUITesting() && ProcessInfo.processInfo.arguments.contains("-uitest-open-fixture-viewer")
    }

    nonisolated static func resetUnitTestUserDefaults() {
        guard isUnitTesting() else { return }
        let suiteName = unitTestDefaultsSuiteName()
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }

    /// Decodes a fixture supplied by the UI-test runner into this app's own
    /// isolated directory. No external test-runner path is ever trusted.
    nonisolated static func uiTestImportFixtureURLs() -> [URL] {
        guard let storageRoot = storageRoot(),
              let encoded = argumentValue(for: "-uitest-import-data"),
              encoded.utf8.count <= maximumUITestFixtureSize * 2,
              let data = Data(base64Encoded: encoded),
              !data.isEmpty,
              data.count <= maximumUITestFixtureSize,
              let fileExtension = argumentValue(for: "-uitest-import-extension")?.lowercased(),
              ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp", "md", "pdf", "mp4", "m4a", "mov", "mp3", "wav", "aiff"].contains(fileExtension) else {
            return []
        }

        let fixtureDirectory = storageRoot.appendingPathComponent("Fixtures", isDirectory: true)
        let requestedCount = Int(argumentValue(for: "-uitest-import-count") ?? "1") ?? 1
        // Allow a scrollable UI-test library within the original 3 MiB payload budget.
        let limit = isUITesting() ? min(60, 3 * maximumUITestFixtureSize / data.count) : 3
        let count = max(1, min(limit, requestedCount))
        do {
            try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
            #if DEBUG
            if isUITesting(), ProcessInfo.processInfo.arguments.contains("-uitest-large-documents") {
                return try ReadingStressFixture.write(in: fixtureDirectory)
            }
            #endif
            var urls = try (1...count).map { index in
                let basename = count == 1 ? "import-fixture" : "import-fixture-\(index)"
                let longName = isUITesting() && ProcessInfo.processInfo.arguments.contains("-uitest-long-filename")
                let prefix = longName ? String(repeating: "秋日摄影作品集_2026.12_精选版本_", count: 4) : ""
                let fixtureURL = fixtureDirectory.appendingPathComponent("\(prefix)\(basename).\(fileExtension)")
                try data.write(to: fixtureURL, options: .atomic)
                return fixtureURL
            }
            // Optional second fixture is limited to an isolated UI-test run.
            if isUITesting(), let extra = argumentValue(for: "-uitest-import-extra-png"),
               extra.utf8.count <= maximumUITestFixtureSize * 2,
               let image = Data(base64Encoded: extra), !image.isEmpty,
               image.count <= maximumUITestFixtureSize {
                let imageURL = fixtureDirectory.appendingPathComponent("mixed-image.png")
                try image.write(to: imageURL, options: .atomic)
                urls.append(imageURL)
            }
            if isUITesting(), let extra = argumentValue(for: "-uitest-import-extra-data"),
               extra.utf8.count <= maximumUITestFixtureSize * 2,
               let extraData = Data(base64Encoded: extra), !extraData.isEmpty,
               extraData.count <= maximumUITestFixtureSize,
               let ext = argumentValue(for: "-uitest-import-extra-extension")?.lowercased(),
               ["m4a", "md"].contains(ext) {
                let extraURL = fixtureDirectory.appendingPathComponent("mixed-media.\(ext)")
                try extraData.write(to: extraURL, options: .atomic)
                urls.append(extraURL)
            }
            #if DEBUG
            if isUITesting(), let encodedPDF = argumentValue(for: "-uitest-sequence-pdf"),
               encodedPDF.utf8.count <= maximumUITestFixtureSize * 2,
               let pdf = Data(base64Encoded: encodedPDF), pdf.count <= maximumUITestFixtureSize,
               let index = urls.firstIndex(where: { $0.lastPathComponent == "mixed-image.png" }) {
                // Filename ordering is the default library sort. Keep the
                // sequence deterministic even if imports finish out of order.
                let image = fixtureDirectory.appendingPathComponent("first.png")
                try Data(contentsOf: urls[index]).write(to: image, options: .atomic)
                urls[index] = image
                let document = fixtureDirectory.appendingPathComponent("reading.pdf")
                let markdown = fixtureDirectory.appendingPathComponent("story.md")
                try pdf.write(to: document, options: .atomic)
                try Data("# Mixed viewer fixture".utf8).write(to: markdown, options: .atomic)
                urls += [document, markdown]
            }
            #endif
            return urls
        } catch {
            Logger.app.error("无法写入 UI 测试图片 fixture: \(error.localizedDescription, privacy: .private)")
            return []
        }
    }

    /// Creates only isolated UI-test media paths; it never alters an imported
    /// or user-owned file. Used to exercise the viewer's real failure path.
    nonisolated static func uiTestUnavailableMediaURL() -> URL? {
        guard isUITesting(), let root = validTestStorageRoot(),
              let scenario = argumentValue(for: "-uitest-unavailable-media"),
              ["missing", "corrupt", "interruptible"].contains(scenario) else { return nil }
        let ext = argumentValue(for: "-uitest-import-extension")?.lowercased() ?? "mp4"
        guard ["mp4", "m4a"].contains(ext) || (ext == "pdf" && scenario == "corrupt")
                || (ext == "md" && scenario == "missing") else { return nil }
        let url = root.appendingPathComponent("Fixtures/unavailable-media.\(ext)")
        if scenario == "corrupt" {
            do { try Data("not a media file".utf8).write(to: url, options: .atomic) }
            catch { return nil }
        }
        #if DEBUG
        if scenario == "interruptible" {
            let source = root.appendingPathComponent("Fixtures/import-fixture.\(ext)")
            do {
                try FileManager.default.copyItem(at: source, to: url)
                try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: url.path)
            }
            catch { return nil }
            let center = DistributedNotificationCenter.default()
            let token = root.lastPathComponent
            center.addObserver(forName: Notification.Name("ImageGallery.UITest.InterruptMedia"), object: token, queue: .main) { _ in
                do {
                    try FileManager.default.removeItem(at: url)
                    DistributedNotificationCenter.default().postNotificationName(
                        Notification.Name("ImageGallery.UITest.MediaInterrupted"), object: token,
                        userInfo: nil, deliverImmediately: true
                    )
                } catch { return }
            }
            center.addObserver(forName: Notification.Name("ImageGallery.UITest.CorruptMedia"), object: token, queue: .main) { _ in
                do {
                    let file = try FileHandle(forWritingTo: url)
                    try file.truncate(atOffset: 0)
                    try file.close()
                    DistributedNotificationCenter.default().postNotificationName(
                        Notification.Name("ImageGallery.UITest.MediaCorrupted"), object: token,
                        userInfo: nil, deliverImmediately: true
                    )
                } catch { return }
            }
            center.addObserver(forName: Notification.Name("ImageGallery.UITest.ReplaceMedia"), object: token, queue: .main) { _ in
                do {
                    let before = try FileManager.default.attributesOfItem(atPath: url.path)
                    guard let modified = before[.modificationDate] as? Date,
                          let inode = before[.systemFileNumber] as? NSNumber else { return }
                    try Data(contentsOf: source).write(to: url, options: .atomic)
                    try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
                    let after = try FileManager.default.attributesOfItem(atPath: url.path)
                    guard let newInode = after[.systemFileNumber] as? NSNumber,
                          inode != newInode,
                          before[.size] as? NSNumber == after[.size] as? NSNumber,
                          after[.modificationDate] as? Date == modified else { return }
                    center.postNotificationName(Notification.Name("ImageGallery.UITest.MediaReplaced"), object: token, userInfo: nil, deliverImmediately: true)
                } catch { return }
            }
            center.addObserver(forName: Notification.Name("ImageGallery.UITest.RestoreMedia"), object: token, queue: .main) { _ in
                do {
                    try Data(contentsOf: source).write(to: url, options: .atomic)
                    DistributedNotificationCenter.default().postNotificationName(
                        Notification.Name("ImageGallery.UITest.MediaRestored"), object: token,
                        userInfo: nil, deliverImmediately: true
                    )
                } catch { return }
            }
        }
        #endif
        return url
    }

    nonisolated static func uiTestLanguageOverride() -> Language? {
        guard isUITesting(), let rawValue = argumentValue(for: "-uitest-language") else { return nil }
        return Language(rawValue: rawValue)
    }

    #if DEBUG
    nonisolated static func uiTestMediaLoadDelay() -> Duration? {
        guard isUITesting(), ProcessInfo.processInfo.arguments.contains("-uitest-delay-media-load") else { return nil }
        return .seconds(2)
    }

    nonisolated static func uiTestPlaybackLifecycleToken() -> String? {
        guard isUITesting(), let root = validTestStorageRoot() else { return nil }
        return root.lastPathComponent
    }
    #endif
}
