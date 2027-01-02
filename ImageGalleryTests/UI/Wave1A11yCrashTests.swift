//
//  Wave1A11yCrashTests.swift
//  ImageGalleryTests
//
//  V6.64.1 + V6.64.2: A11y + Crash Reporter 单元测试
//  - Copy.Settings.a11yShortcutPrefix / a11yActionOnSelectedHint 锁定
//  - AppVersion.shortString 锁定
//  - CrashReporter.logDirectory 路径正确
//  - SettingsLinks 真 URL (非 placeholder)
//

import Foundation
import Testing

@testable import ImageGallery

struct Wave1A11yCrashTests {

    // MARK: - Copy.a11y* (V6.64.1)

    @Test func a11yShortcutPrefixIsLocked() {
        // 锁定 VoiceOver help 前缀 "快捷键"——防未来改动破坏 toolbar a11y
        #expect(Copy.Settings.a11yShortcutPrefix == TestCopy.string("a11yShortcutPrefix"))
    }

    @Test func a11yActionOnSelectedHintIncludesCount() {
        #expect(Copy.Settings.a11yActionOnSelectedHint(5) == TestCopy.format("a11yActionOnSelectedHint", 5))
    }

    // MARK: - Copy.Settings.helpRevealCrashLogs (V6.64.2)

    @Test func helpRevealCrashLogsIsLocked() {
        #expect(Copy.Settings.helpRevealCrashLogs == TestCopy.string("helpRevealCrashLogs"))
    }

    // MARK: - AppVersion.shortString (V6.64.2)

    @Test func appVersionShortStringFormat() {
        // V6.64.2: shortString 用于 crash log header — "1.0 (1)"
        let v = AppVersion(marketing: "6.64", build: "100")
        #expect(v.shortString == "6.64 (100)")
    }

    // MARK: - SettingsLinks 真 URL (V6.64.2)

    @Test func settingsLinksPointToRealGitHubRepo() {
        // 仓库迁移后指向 Serendipity-026/ImageGallery（此前为占位 "github.com/" 与旧用户名）
        #expect(SettingsLinks.projectHomepage.contains("Serendipity-026/ImageGallery"))
        #expect(SettingsLinks.helpDocs.contains("Serendipity-026/ImageGallery"))
        #expect(SettingsLinks.issueTracker.contains("Serendipity-026/ImageGallery"))
        #expect(SettingsLinks.issueTracker.contains("/issues"))
    }

    // MARK: - CrashReporter.logDirectory (V6.64.2)

    @Test func crashReporterLogDirectoryIsLibraryLogs() {
        // V6.64.2: ~/Library/Logs/ImageGallery/ — 跟 macOS Apple 系统 log 规范一致
        let dir = CrashReporter.logDirectory()
        let pathComponents = dir.pathComponents
        #expect(pathComponents.contains("Library"))
        #expect(pathComponents.contains("Logs"))
        #expect(pathComponents.contains("ImageGallery"))
    }
}
