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

    nonisolated static func isUITestLaunchRequested() -> Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["IMAGEGALLERY_UI_TEST"] == "1"
        #else
        return false
        #endif
    }

    /// UI-test isolation is available only in Debug builds and requires both an
    /// explicit test environment flag and a root supplied by the test runner.
    nonisolated static func isUITesting() -> Bool {
        #if DEBUG
        guard isUITestLaunchRequested(),
              validTestStorageRoot() != nil,
              let suiteName = argumentValue(for: "-uitest-defaults-suite") else {
            return false
        }
        return suiteName.hasPrefix("com.iridescent.ImageGallery.UITests.")
        #else
        return false
        #endif
    }

    nonisolated static func storageRoot() -> URL? {
        guard isUITesting() else { return nil }
        return validTestStorageRoot()
    }

    nonisolated static func userDefaults() -> UserDefaults {
        guard isUITesting(),
              let suiteName = argumentValue(for: "-uitest-defaults-suite"),
              !suiteName.isEmpty,
              let defaults = UserDefaults(suiteName: suiteName) else {
            return .standard
        }
        return defaults
    }

    nonisolated static func modelConfiguration() -> ModelConfiguration {
        guard let storageRoot = storageRoot() else { return ModelConfiguration() }

        Logger.app.info("接受 UI 测试存储配置: \(uiTestConfigurationSummary(), privacy: .public)")

        do {
            try FileManager.default.createDirectory(
                at: storageRoot,
                withIntermediateDirectories: true
            )
        } catch {
            Logger.app.error("无法创建 UI 测试隔离目录: \(error.localizedDescription, privacy: .public)")
        }

        return ModelConfiguration(
            "ImageGalleryUITests",
            url: storageRoot.appendingPathComponent("ImageGallery.store")
        )
    }

    nonisolated static func uiTestConfigurationSummary() -> String {
        let root = argumentValue(for: "-uitest-storage-root") ?? "<missing>"
        let suite = argumentValue(for: "-uitest-defaults-suite") ?? "<missing>"
        return "root=\(root), suite=\(suite), rootAccepted=\(validTestStorageRoot() != nil)"
    }

    /// Decodes a fixture supplied by the UI-test runner into this app's own
    /// isolated directory. No external test-runner path is ever trusted.
    nonisolated static func uiTestImportFixtureURL() -> URL? {
        guard let storageRoot = storageRoot(),
              let encoded = argumentValue(for: "-uitest-import-data"),
              encoded.utf8.count <= maximumUITestFixtureSize * 2,
              let data = Data(base64Encoded: encoded),
              !data.isEmpty,
              data.count <= maximumUITestFixtureSize,
              let fileExtension = argumentValue(for: "-uitest-import-extension")?.lowercased(),
              ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"].contains(fileExtension) else {
            return nil
        }

        let fixtureDirectory = storageRoot.appendingPathComponent("Fixtures", isDirectory: true)
        let fixtureURL = fixtureDirectory.appendingPathComponent("import-fixture.\(fileExtension)")
        do {
            try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
            try data.write(to: fixtureURL, options: .atomic)
            return fixtureURL
        } catch {
            Logger.app.error("无法写入 UI 测试图片 fixture: \(error.localizedDescription, privacy: .public)")
            return nil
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
        let explicitContainerSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/\(bundleID)/Data/Library/Application Support", isDirectory: true)

        var supportDirectories = [explicitContainerSupport]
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
