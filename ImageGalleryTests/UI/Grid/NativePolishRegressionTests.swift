//
//  NativePolishRegressionTests.swift
//  ImageGalleryTests
//
//  NP-003: executable regression contracts for audit findings that are fixed
//  by later Photos-native polish tasks.
//

import AppKit
import XCTest
@testable import ImageGallery

private final class ReopenMenuTarget: NSObject {
    private(set) var invocationCount = 0

    @objc func reopenMainWindow(_ sender: Any?) {
        invocationCount += 1
    }
}

nonisolated final class NativePolishRegressionTests: XCTestCase {
    /// NP-302: choosing list in Settings updates the single persisted content
    /// mode consumed by the actual renderer.
    @MainActor func test_thumbnailListPreferenceControlsRenderedViewMode() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)
        let model = ContentViewModel(settings: settings)

        settings.appViewMode = .list

        XCTAssertEqual(model.viewMode, .list,
                       "The Settings view-mode preference should render list mode")
        XCTAssertEqual(defaults.string(forKey: UserDefaultsKeys.viewModeRaw), ViewMode.list.rawValue)

        let relaunchedModel = ContentViewModel(settings: UserSettings(defaults: defaults))
        XCTAssertEqual(relaunchedModel.viewMode, .list,
                       "The same content mode should survive relaunch")
    }

    @MainActor func test_deprecatedThumbnailLayoutValueCannotOverrideContentViewMode() {
        let defaults = FakeUserDefaults()
        defaults.set(ViewMode.list.rawValue, forKey: UserDefaultsKeys.viewModeRaw)
        defaults.set(3, forKey: UserDefaultsKeys.thumbnailLayoutMode)

        let model = ContentViewModel(settings: UserSettings(defaults: defaults))

        XCTAssertEqual(model.viewMode, .list,
                       "Only ViewMode may select the rendered content mode")
    }

    /// NP-203: a document-style macOS app should remain running after its last
    /// main window closes so the menu bar can create/reopen a window.
    @MainActor func test_closingLastWindowKeepsApplicationRunning() {
        let delegate = AppDelegate()

        XCTAssertFalse(
            delegate.applicationShouldTerminateAfterLastWindowClosed(.shared),
            "Closing the last window should not terminate the app"
        )
    }

    @MainActor func test_dockReopenRequestsMainWindowWhenOnlyAuxiliaryWindowsAreVisible() {
        let delegate = AppDelegate()
        var reopenCount = 0
        delegate.registerMainWindowReopenAction { reopenCount += 1 }

        delegate.requestMainWindowReopen(hasVisibleMainWindow: false)
        XCTAssertEqual(reopenCount, 1)

        delegate.requestMainWindowReopen(hasVisibleMainWindow: true)
        XCTAssertEqual(reopenCount, 1)

        delegate.requestMainWindowReopen(hasVisibleMainWindow: false)
        XCTAssertEqual(reopenCount, 2)
    }

    @MainActor func test_windowlessRestorationFallbackInvokesApplicationWindowCommand() {
        let target = ReopenMenuTarget()
        let mainMenu = NSMenu()
        let windowMenu = NSMenu()
        windowMenu.addItem(
            NSMenuItem(
                title: "Minimize",
                action: #selector(NSWindow.performMiniaturize(_:)),
                keyEquivalent: "m"
            )
        )
        let reopenItem = NSMenuItem(
            title: MainWindowReopenCommandBridge.title,
            action: #selector(ReopenMenuTarget.reopenMainWindow(_:)),
            keyEquivalent: ""
        )
        reopenItem.target = target
        windowMenu.addItem(reopenItem)
        let windowRoot = NSMenuItem(title: "Window", action: nil, keyEquivalent: "")
        windowRoot.submenu = windowMenu
        mainMenu.addItem(windowRoot)

        XCTAssertTrue(MainWindowReopenCommandBridge.performReopenCommand(in: mainMenu))
        XCTAssertEqual(target.invocationCount, 1)
    }

    @MainActor func test_settingsAndMainWindowUseDistinctAppKitIdentities() {
        XCTAssertNotEqual(
            MainWindowScenePolicy.windowIdentifier,
            SettingsWindowScenePolicy.windowIdentifier
        )
    }
}
