//
//  SettingsWindowIsolationTest.swift
//  ImageGalleryUITests
//
//  NP-205: Settings remains an auxiliary scene and never inherits main-window
//  identity, focused actions, or reopen lifecycle behavior.
//

import XCTest

final class SettingsWindowIsolationTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_settingsRemainsIsolatedWhenMainWindowClosesAndReopens() {
        let mainWindow = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        XCTAssertEqual(app.windows.count, 1)

        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()
        let twoWindows = NSPredicate { _, _ in self.app.windows.count == 2 }
        expectation(for: twoWindows, evaluatedWith: app)
        waitForExpectations(timeout: 3)
        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        XCTAssertNotEqual(settingsWindow.identifier, mainWindow.identifier)
        XCTAssertEqual(app.windows.count, 2)

        settingsWindow.click()
        app.menuBars.menuBarItems["文件"].click()
        let importCommand = app.menuItems["导入文件…"]
        XCTAssertTrue(importCommand.waitForExistence(timeout: 3))
        XCTAssertFalse(importCommand.isEnabled,
                       "Settings focus must not inherit main-window focused actions")
        app.typeKey(.escape, modifierFlags: [])

        mainWindow.buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        XCTAssertFalse(mainWindow.exists)
        XCTAssertEqual(app.windows.count, 1)
        XCTAssertNotEqual(app.state, .notRunning)

        app.menuBars.menuBarItems["窗口"].click()
        let showLibrary = app.menuItems["显示图库"]
        XCTAssertTrue(showLibrary.waitForExistence(timeout: 3))
        showLibrary.click()

        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.exists)
        XCTAssertEqual(app.windows.count, 2,
                       "Reopening the library must preserve but never reclassify Settings")
    }
}
