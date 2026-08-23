import XCTest

final class LibraryBackupSettingsUITest: BaseUITestCase {
    func test_settingsInformationArchitectureKeepsEachTabFocused() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))

        settingsWindow.buttons["通用"].click()
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsViewModePicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.buttons["settingsResetAllButton"].exists)
        XCTAssertTrue(settingsWindow.staticTexts["所有偏好设置"].exists)
        attachScreenshot(of: settingsWindow, named: "01-settings-general-p1")

        settingsWindow.buttons["图库"].click()
        XCTAssertTrue(settingsWindow.buttons["settingsCreateLibraryBackup"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.buttons["settingsRestoreLibraryBackup"].exists)
        XCTAssertTrue(settingsWindow.buttons["settingsLibraryHealthCheck"].exists)
        XCTAssertTrue(settingsWindow.buttons["settingsOpenLogsButton"].exists)
        XCTAssertTrue(settingsWindow.staticTexts["维护"].exists)
        XCTAssertTrue(settingsWindow.staticTexts["高级"].exists)
        attachScreenshot(of: settingsWindow, named: "02-settings-library-p1")

        settingsWindow.buttons["查看"].click()
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsThumbnailDensityPicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsThumbnailCacheQualityPicker"].exists)
        XCTAssertTrue(settingsWindow.staticTexts["显示收藏与评分角标"].exists,
                      "Viewing settings should name the independent favorite and rating badges accurately")
        XCTAssertFalse(settingsWindow.descendants(matching: .any)["settingsViewModePicker"].exists)
        attachScreenshot(of: settingsWindow, named: "03-settings-viewing-p1")
    }

    func test_libraryHealthCheckPresentsReadOnlyScanFlow() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.buttons["图库"].click()

        let healthButton = settingsWindow.buttons["settingsLibraryHealthCheck"]
        XCTAssertTrue(healthButton.waitForExistence(timeout: 3))
        healthButton.click()

        let scanButton = app.buttons["libraryHealthScan"]
        XCTAssertTrue(scanButton.waitForExistence(timeout: 3))
        scanButton.click()
        let healthy = app.descendants(matching: .any)["libraryHealthHealthy"]
        let issues = app.descendants(matching: .any)["libraryHealthIssueList"]
        XCTAssertTrue(healthy.waitForExistence(timeout: 5) || issues.waitForExistence(timeout: 1))
        attachScreenshot(of: app.windows.firstMatch, named: "np904-library-health")
    }

    func test_backupAndRestoreActionsAreAvailableInLibrarySettings() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        let library = settingsWindow.buttons["图库"]
        XCTAssertTrue(library.waitForExistence(timeout: 3))
        library.click()

        XCTAssertTrue(settingsWindow.buttons["settingsCreateLibraryBackup"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.buttons["settingsRestoreLibraryBackup"].waitForExistence(timeout: 3))
    }

    func test_settingsWindowFrameStaysStableAcrossRepeatedTabChanges() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        let initialFrame = settingsWindow.frame
        let tabs = ["图库", "查看", "通用"]

        for index in 0..<30 {
            let tab = settingsWindow.buttons[tabs[index % tabs.count]]
            XCTAssertTrue(tab.waitForExistence(timeout: 1))
            tab.click()
            XCTAssertEqual(settingsWindow.frame.width, initialFrame.width, accuracy: 1)
            XCTAssertEqual(settingsWindow.frame.height, initialFrame.height, accuracy: 1)
        }
    }

    private func attachScreenshot(of element: XCUIElement, named name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
