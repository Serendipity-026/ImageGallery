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
              ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"].contains(fileExtension) else {
            return []
        }

        let fixtureDirectory = storageRoot.appendingPathComponent("Fixtures", isDirectory: true)
        let requestedCount = Int(argumentValue(for: "-uitest-import-count") ?? "1") ?? 1
        let count = max(1, min(3, requestedCount))
        do {
            try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
            return try (1...count).map { index in
                let basename = count == 1 ? "import-fixture" : "import-fixture-\(index)"
                let fixtureURL = fixtureDirectory.appendingPathComponent("\(basename).\(fileExtension)")
                try data.write(to: fixtureURL, options: .atomic)
                return fixtureURL
            }
        } catch {
            Logger.app.error("无法写入 UI 测试图片 fixture: \(error.localizedDescription, privacy: .private)")
            return []
        }
    }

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
