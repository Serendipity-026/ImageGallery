//
//  AppRuntimeEnvironment.swift
//  ImageGallery
//
//  Keeps UI-test storage isolated from a developer's normal application data.
//

import Foundation
import SwiftData
import os

enum AppRuntimeEnvironment {
    nonisolated private static let maximumUITestFixtureSize = 1_024 * 1_024

    /// Unit tests are hosted inside ImageGallery.app, so the app entry point is
    /// initialized before the test bundle starts running. Detect that host
    /// process and keep it away from the developer's persistent library.
    nonisolated static func isUnitTesting() -> Bool {
        #if DEBUG
        // XCUIApplication can inherit XCTest session variables from its runner.
        // The explicit UI-test contract must win over those ambient values.
        guard !isUITestLaunchRequested() else { return false }
        let environment = ProcessInfo.processInfo.environment
        return environment["XCTestConfigurationFilePath"] != nil ||
            environment["XCTestSessionIdentifier"] != nil
        #else
        return false
        #endif
    }

    nonisolated static func isUITestLaunchRequested() -> Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["IMAGEGALLERY_UI_TEST"] == "1"
        #else
        return false
        #endif
    }

    /// An argument-only isolated review route for launching a Debug app through
    /// macOS Launch Services. `open -n --args` preserves arguments but not
    /// caller environment variables, so it cannot use `IMAGEGALLERY_UI_TEST`.
    /// This remains isolated only after `isUITesting()` validates both the
    /// UUID-scoped storage root and the dedicated defaults suite.
    nonisolated static func isIsolatedReviewLaunchRequested() -> Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-isolated-review")
        #else
        return false
        #endif
    }

    /// UI-test isolation is available only in Debug builds and requires both an
    /// explicit test environment flag and a root supplied by the test runner.
    nonisolated static func isUITesting() -> Bool {
        #if DEBUG
        guard (isUITestLaunchRequested() || isIsolatedReviewLaunchRequested()),
              validTestStorageRoot() != nil,
              let suiteName = argumentValue(for: "-uitest-defaults-suite") else {
            return false
        }
        return suiteName.hasPrefix("com.iridescent.ImageGallery.UITests.")
        #else
        return false
        #endif
    }

    nonisolated static func isTesting() -> Bool {
        isUnitTesting() || isUITesting()
    }

    /// Manual review can retain its validated isolated library across launches.
    /// Automated UI tests always clean up, even if the flag is accidentally set.
    nonisolated static func shouldRemoveTestStorageOnTermination() -> Bool {
        shouldRemoveTestStorageOnTermination(
            isUITesting: isUITesting(),
            isAutomatedTest: isUITestLaunchRequested(),
            isReview: isIsolatedReviewLaunchRequested(),
            preserveRequested: ProcessInfo.processInfo.arguments.contains("-isolated-review-preserve-storage")
        )
    }

    nonisolated static func shouldRemoveTestStorageOnTermination(
        isUITesting: Bool, isAutomatedTest: Bool, isReview: Bool, preserveRequested: Bool
    ) -> Bool {
        isUITesting && (isAutomatedTest || !isReview || !preserveRequested)
    }

    nonisolated static func isPerformanceFixtureLaunch() -> Bool {
        ProcessInfo.processInfo.environment["IMAGEGALLERY_PERFORMANCE_FIXTURE"] == "1" &&
            validPerformanceStorageRoot() != nil &&
            performanceDefaultsSuiteName() != nil
    }

    nonisolated static func performanceFixtureRequest() -> (action: String, count: Int, seed: UInt64)? {
        guard isPerformanceFixtureLaunch(),
              let action = argumentValue(for: "-performance-fixture-action"),
              ["prepare", "verify"].contains(action),
              let countValue = argumentValue(for: "-performance-fixture-count"),
              let count = Int(countValue),
              let seedValue = argumentValue(for: "-performance-fixture-seed"),
              let seed = UInt64(seedValue) else { return nil }
        return (action, count, seed)
    }

    /// Accepts an aggregate-metrics destination only inside the validated
    /// performance fixture root. Normal launches and arbitrary paths are
    /// rejected so profiling cannot become a general-purpose file writer.
    nonisolated static func performanceMetricsFileURL() -> URL? {
        guard isPerformanceFixtureLaunch(),
              let root = validPerformanceStorageRoot(),
              let path = argumentValue(for: "-performance-metrics-file"),
              path.hasPrefix("/") else { return nil }
        let candidate = URL(fileURLWithPath: path, isDirectory: false)
            .standardizedFileURL
        let metricsDirectory = root
            .appendingPathComponent("Metrics", isDirectory: true)
            .standardizedFileURL
        guard candidate.pathExtension == "json",
              candidate.deletingLastPathComponent() == metricsDirectory else { return nil }
        return candidate
    }

    /// DS-08.2 varies whitespace only in the isolated test process. A normal
    /// launch (including the standard reference run) reads the original values.
    nonisolated static let densitySample: (browser: Double, inspector: CGFloat)? = {
        #if DEBUG
        guard isUITesting() else { return nil }
        switch argumentValue(for: "-uitest-density-sample") {
        case "compact": return (2, 4)
        case "relaxed": return (8, 12)
        default: return nil
        }
        #else
        return nil
        #endif
    }()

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

    nonisolated static func shouldRunStartupRecovery() -> Bool {
        !isUnitTesting()
    }

    nonisolated static func shouldRunMainWindowStartupEffects() -> Bool {
        !isUnitTesting()
    }

    nonisolated static func storageRoot() -> URL? {
        if isPerformanceFixtureLaunch() { return validPerformanceStorageRoot() }
        guard isUITesting() else { return nil }
        return validTestStorageRoot()
    }

    /// Complete backup boundary. Production SwiftData stores `default.store`
    /// directly in Application Support, while managed originals live below
    /// `ImageGallery/`. Isolated launches intentionally keep both under their
    /// supplied root.
    nonisolated static func libraryBackupRoot() -> URL {
        if let isolatedRoot = storageRoot() { return isolatedRoot }
        return FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
    }

    /// SwiftData's store sits directly at the backup boundary. Maintenance
    /// code uses this explicit path to avoid copying WAL sidecars as files.
    nonisolated static func persistentStoreURL() -> URL {
        if let isolatedRoot = storageRoot() {
            return isolatedRoot.appendingPathComponent("ImageGallery.store")
        }
        return libraryBackupRoot().appendingPathComponent("default.store")
    }

    nonisolated static func userDefaults() -> UserDefaults {
        if isPerformanceFixtureLaunch(),
           let suiteName = performanceDefaultsSuiteName(),
           let defaults = UserDefaults(suiteName: suiteName) {
            return defaults
        }
        if isUnitTesting(),
           let defaults = UserDefaults(suiteName: unitTestDefaultsSuiteName()) {
            return defaults
        }
        guard isUITesting(),
              let suiteName = argumentValue(for: "-uitest-defaults-suite"),
              !suiteName.isEmpty,
              let defaults = UserDefaults(suiteName: suiteName) else {
            return .standard
        }
        return defaults
    }

    nonisolated static func modelConfiguration() -> ModelConfiguration {
        if isUnitTesting() {
            return ModelConfiguration(
                "ImageGalleryUnitTestHost",
                isStoredInMemoryOnly: true,
                groupContainer: .none,
                cloudKitDatabase: .none
            )
        }
        guard let storageRoot = storageRoot() else { return ModelConfiguration() }

        Logger.app.info("接受隔离存储配置: \(isolatedConfigurationSummary(), privacy: .public)")

        purgeStaleUITestRoots()
        do {
            try FileManager.default.createDirectory(
                at: storageRoot,
                withIntermediateDirectories: true
            )
        } catch {
            Logger.app.error("无法创建 UI 测试隔离目录: \(error.localizedDescription, privacy: .private)")
        }

        return ModelConfiguration(
            isPerformanceFixtureLaunch() ? "ImageGalleryPerformance" : "ImageGalleryUITests",
            url: persistentStoreURL()
        )
    }

    /// A UI-test run leaves one UUID root behind per test, and the sandboxed
    /// runner cannot delete them: only this app can write under its own
    /// Application Support. A full matrix creates dozens of them, so isolate
    /// launches prune stale siblings here. The two-hour floor is far longer
    /// than any single run, so a concurrent run is never touched.
    nonisolated static func purgeStaleUITestRoots(olderThan age: TimeInterval = 2 * 60 * 60) {
        guard isUITesting(), let root = validTestStorageRoot() else { return }
        let parent = root.deletingLastPathComponent()
        let cutoff = Date().addingTimeInterval(-age)
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: parent,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return }
        for child in children {
            guard child.lastPathComponent != root.lastPathComponent,
                  UUID(uuidString: child.lastPathComponent) != nil,
                  let modified = try? child
                      .resourceValues(forKeys: [.contentModificationDateKey])
                      .contentModificationDate,
                  modified < cutoff else { continue }
            try? FileManager.default.removeItem(at: child)
        }
    }

    nonisolated static func isolatedConfigurationSummary() -> String {
        if isPerformanceFixtureLaunch() {
            let root = argumentValue(for: "-performance-storage-root") ?? "<missing>"
            let suite = argumentValue(for: "-performance-defaults-suite") ?? "<missing>"
            return "kind=performance, root=\(root), suite=\(suite), rootAccepted=\(validPerformanceStorageRoot() != nil)"
        }
        return "kind=ui-test, \(uiTestConfigurationSummary())"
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

    nonisolated private static func argumentValue(for flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }

    nonisolated static func uiTestLanguageOverride() -> Language? {
        guard isUITesting(), let rawValue = argumentValue(for: "-uitest-language") else { return nil }
        return Language(rawValue: rawValue)
    }

    nonisolated private static func unitTestDefaultsSuiteName() -> String {
        let environment = ProcessInfo.processInfo.environment
        let session = environment["XCTestSessionIdentifier"] ??
            String(ProcessInfo.processInfo.processIdentifier)
        return "com.iridescent.ImageGallery.UnitTestHost.\(session)"
    }

    nonisolated private static func performanceDefaultsSuiteName() -> String? {
        guard let value = argumentValue(for: "-performance-defaults-suite"),
              value.hasPrefix("com.iridescent.ImageGallery.Performance.") else { return nil }
        return value
    }

    /// Release profiling is redirected only to a UUID child of the app's own
    /// PerformanceRuns directory. An environment flag, an isolated defaults
    /// suite, and this path validation are all required together.
    nonisolated private static func validPerformanceStorageRoot() -> URL? {
        guard ProcessInfo.processInfo.environment["IMAGEGALLERY_PERFORMANCE_FIXTURE"] == "1",
              let path = argumentValue(for: "-performance-storage-root"),
              path.hasPrefix("/") else { return nil }
        let candidate = URL(fileURLWithPath: path, isDirectory: true)
            .standardizedFileURL
            .resolvingSymlinksInPath()
        guard UUID(uuidString: candidate.lastPathComponent) != nil else { return nil }

        let bundleID = Bundle.main.bundleIdentifier ?? "com.iridescent.ImageGallery"
        let explicitContainerSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/\(bundleID)/Data/Library/Application Support", isDirectory: true)
        var supportDirectories = [explicitContainerSupport]
        if let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            supportDirectories.append(applicationSupport)
        }
        let acceptedBases = supportDirectories.map {
            $0.appendingPathComponent("ImageGallery/PerformanceRuns", isDirectory: true)
                .standardizedFileURL
                .resolvingSymlinksInPath()
        }
        guard acceptedBases.contains(where: { candidate.deletingLastPathComponent() == $0 }) else { return nil }
        return candidate
    }

    /// Only the test runner's UUID child directories are accepted. This keeps a
    /// Debug launch argument from redirecting the app-managed library elsewhere.
    nonisolated private static func validTestStorageRoot() -> URL? {
        guard let path = argumentValue(for: "-uitest-storage-root"),
              path.hasPrefix("/") else {
            return nil
        }

        let candidate = URL(fileURLWithPath: path, isDirectory: true)
            .standardizedFileURL
            .resolvingSymlinksInPath()
        let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first
        let bundleID = Bundle.main.bundleIdentifier ?? "com.iridescent.ImageGallery"
        // `homeDirectoryForCurrentUser` resolves inside the container for a
        // sandboxed build and to the real home otherwise, so this base stays
        // inside the app's own home in both postures. The UI-test runner
        // derives its path from the same rule and never needs to create one:
        // only the app can write under its own Application Support.
        let explicitUserSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
        let explicitContainerSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/\(bundleID)/Data/Library/Application Support", isDirectory: true)

        var supportDirectories = [explicitUserSupport, explicitContainerSupport]
        if let applicationSupport {
            supportDirectories.append(applicationSupport)
        }
        let bases = supportDirectories.map {
            $0.appendingPathComponent("ImageGallery/UITestRuns", isDirectory: true)
                .standardizedFileURL
                .resolvingSymlinksInPath()
        }
        guard !bases.isEmpty else {
            return nil
        }

        guard bases.contains(where: {
            candidate.path != $0.path && candidate.path.hasPrefix($0.path + "/")
        }),
              UUID(uuidString: candidate.lastPathComponent) != nil else {
            return nil
        }
        // A UI-test runner and the sandboxed app can observe the new directory
        // at different moments. The UUID child and controlled parent are the
        // security boundary; modelConfiguration() creates the child if needed.
        return candidate
    }
}
