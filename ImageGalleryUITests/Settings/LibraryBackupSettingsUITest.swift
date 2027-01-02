import XCTest

final class LibraryBackupSettingsUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_archivedFilmstripHasNoSettingsControls() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let command = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(command.waitForExistence(timeout: 3))
        command.click()
        let window = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        window.buttons[TestCopy.string("settingsCategoryViewing")].click()
        XCTAssertTrue(window.descendants(matching: .any)["settingsThumbnailDensityPicker"].waitForExistence(timeout: 5))
        XCTAssertFalse(window.descendants(matching: .any)["settingsViewerFilmstripVisibleToggle"].exists)
        XCTAssertFalse(window.descendants(matching: .any)["settingsViewerFilmstripDensityPicker"].exists)
    }

    @MainActor
    func test_settingsInformationArchitectureKeepsEachTabFocused() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let settingsCommand = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))

        settingsWindow.buttons[TestCopy.string("settingsCategoryGeneral")].click()
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsViewModePicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.buttons["settingsResetAllButton"].exists)
        XCTAssertTrue(settingsWindow.staticTexts[TestCopy.string("settingsResetAllLabel")].exists)
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsShowAdvancedSettingsToggle"].exists)
        attachBaselineScreenshot(of: settingsWindow, named: "01-settings-general-p1")

        settingsWindow.buttons[TestCopy.string("settingsCategoryLibrary")].click()
        XCTAssertTrue(settingsWindow.buttons["settingsCreateLibraryBackup"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.buttons["settingsRestoreLibraryBackup"].exists)
        XCTAssertTrue(settingsWindow.staticTexts[TestCopy.string("settingsGroupMaintenance")].exists)
        XCTAssertFalse(settingsWindow.descendants(matching: .any)["settingsShowAdvancedSettingsToggle"].exists)

        // Diagnostics is progressive disclosure: the health check and the log
        // viewer only mount once "显示高级设置" is on, so the default state has
        // to be asserted before flipping the switch.
        XCTAssertFalse(settingsWindow.buttons["settingsLibraryHealthCheck"].exists,
                       "Diagnostics must stay collapsed until advanced settings are enabled")
        attachBaselineScreenshot(of: settingsWindow, named: "design-library-default")
        settingsWindow.buttons[TestCopy.string("settingsCategoryGeneral")].click()
        let advancedToggle = settingsWindow
            .descendants(matching: .any)["settingsShowAdvancedSettingsToggle"]
        XCTAssertTrue(
            reveal(advancedToggle, in: settingsWindow),
            "General settings should expose the advanced-settings switch"
        )
        if (advancedToggle.value as? String) != "1" {
            advancedToggle.click()
        }
        settingsWindow.buttons[TestCopy.string("settingsCategoryLibrary")].click()
        XCTAssertTrue(
            reveal(settingsWindow.buttons["settingsLibraryHealthCheck"], in: settingsWindow),
            "Enabling advanced settings should mount the library health check"
        )
        XCTAssertTrue(settingsWindow.buttons["settingsOpenLogsButton"].exists)
        XCTAssertTrue(settingsWindow.staticTexts[TestCopy.string("settingsAdvancedTitle")].exists)
        attachBaselineScreenshot(of: settingsWindow, named: "02-settings-library-p1")

        settingsWindow.buttons[TestCopy.string("settingsCategoryViewing")].click()
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsThumbnailDensityPicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(settingsWindow.descendants(matching: .any)["settingsThumbnailCacheQualityPicker"].exists)
        XCTAssertFalse(settingsWindow.descendants(matching: .any)["settingsShowAdvancedSettingsToggle"].exists)
        XCTAssertFalse(settingsWindow.staticTexts["显示收藏标记"].exists)
        XCTAssertFalse(settingsWindow.descendants(matching: .any)["settingsViewModePicker"].exists)
        attachBaselineScreenshot(of: settingsWindow, named: "03-settings-viewing-p1")
    }

    @MainActor
    func test_libraryHealthCheckPresentsReadOnlyScanFlow() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let settingsCommand = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        // Diagnostics is progressive disclosure: the health-check row only
        // mounts once "显示高级设置" is on, so the switch has to be flipped
        // before the button can exist.
        settingsWindow.buttons[TestCopy.string("settingsCategoryGeneral")].click()
        let advancedToggle = settingsWindow
            .descendants(matching: .any)["settingsShowAdvancedSettingsToggle"]
        XCTAssertTrue(
            reveal(advancedToggle, in: settingsWindow),
            "General settings should expose the advanced-settings switch"
        )
        if (advancedToggle.value as? String) != "1" {
            advancedToggle.click()
        }
        settingsWindow.buttons[TestCopy.string("settingsCategoryLibrary")].click()

        let healthButton = settingsWindow.buttons["settingsLibraryHealthCheck"]
        XCTAssertTrue(
            reveal(healthButton, in: settingsWindow),
            "Turning on advanced settings should mount the library health check"
        )
        healthButton.click()

        let scanButton = app.buttons["libraryHealthScan"]
        XCTAssertTrue(scanButton.waitForExistence(timeout: 3))
        let actions = scanButton.frame.union(app.buttons["libraryHealthDone"].frame)
        XCTAssertEqual(actions.midX, settingsWindow.frame.midX, accuracy: 2)
        scanButton.click()
        let healthy = app.descendants(matching: .any)["libraryHealthHealthy"]
        let issues = app.descendants(matching: .any)["libraryHealthIssueList"]
        XCTAssertTrue(healthy.waitForExistence(timeout: 5) || issues.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["libraryHealthDone"].isHittable, "The dialog footer must remain available after a scan")
        attachBaselineScreenshot(of: app.windows.firstMatch, named: "np904-library-health")
    }

    @MainActor
    func test_browserInstallationDialogKeepsActionsAccessible() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let settingsCommand = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.buttons[TestCopy.string("settingsCategoryBrowser")].click()
        let install = settingsWindow.buttons["settingsInstallSafariExtensionButton"]
        XCTAssertTrue(install.waitForExistence(timeout: 5))
        attachBaselineScreenshot(of: settingsWindow, named: "design-browser")
        install.click()

        let done = app.buttons["settingsBrowserInstallDoneButton"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertTrue(done.isHittable)
        XCTAssertTrue(app.buttons["settingsSafariInstallRecheck"].exists)
        XCTAssertTrue(app.staticTexts[TestCopy.string("settingsBrowserInstallTitle")].exists)
        attachBaselineScreenshot(of: settingsWindow, named: "design-install")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(done.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_resetConfirmationCanBeCancelledWithoutApplyingPreferences() {
        app.typeKey(",", modifierFlags: .command)
        let reset = app.buttons["settingsResetAllButton"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.click()
        let prompt = app.staticTexts[TestCopy.string("settingsResetConfirmTitle")]
        XCTAssertTrue(prompt.waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(prompt.waitForNonExistence(timeout: 3))
        XCTAssertTrue(reset.isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["settingsResetCompletionFeedback"].exists)
    }

    @MainActor
    func test_backupAndRestoreActionsAreAvailableInLibrarySettings() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let settingsCommand = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        let library = settingsWindow.buttons[TestCopy.string("settingsCategoryLibrary")]
        XCTAssertTrue(library.waitForExistence(timeout: 3))
        library.click()

        XCTAssertTrue(settingsWindow.buttons["settingsCreateLibraryBackup"].waitForExistence(timeout: 3))
        let create = settingsWindow.buttons["settingsCreateLibraryBackup"]
        let preferences = settingsWindow.buttons["settingsResetLibraryButton"]
        let restore = settingsWindow.buttons["settingsRestoreLibraryBackup"]
        XCTAssertTrue(restore.waitForExistence(timeout: 3))
        XCTAssertTrue(preferences.exists)
        XCTAssertLessThan(create.frame.maxY, preferences.frame.minY)
        XCTAssertLessThan(preferences.frame.maxY, restore.frame.minY)
        XCTAssertEqual(preferences.frame.maxX, restore.frame.maxX, accuracy: 1)
    }

    @MainActor
    func test_settingsWindowFrameStaysStableAcrossRepeatedTabChanges() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        let settingsCommand = app.menuItems[TestSystemCopy.settingsMenuItem.text]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        let initialFrame = settingsWindow.frame
        let tabs = [TestCopy.string("settingsCategoryLibrary"), TestCopy.string("settingsCategoryViewing"), TestCopy.string("settingsCategoryGeneral")]

        for index in 0..<30 {
            let tab = settingsWindow.buttons[tabs[index % tabs.count]]
            XCTAssertTrue(tab.waitForExistence(timeout: 1))
            tab.click()
            XCTAssertEqual(settingsWindow.frame.width, initialFrame.width, accuracy: 1)
            XCTAssertEqual(settingsWindow.frame.height, initialFrame.height, accuracy: 1)
        }
    }

    /// A standard-size Settings window does not create rows that sit below the
    /// fold. Scroll the pane until the element mounts, then stop. Rows can be
    /// above the current offset after a tab switch, so both directions are
    /// tried before reporting absence.
    @discardableResult
    @MainActor
    private func reveal(_ element: XCUIElement, in container: XCUIElement) -> Bool {
        if element.waitForExistence(timeout: 2) { return true }
        for delta in [CGFloat(1), -1] {
            for _ in 0..<8 where !element.exists {
                container.scroll(byDeltaX: 0, deltaY: delta)
            }
            if element.waitForExistence(timeout: 1) { return true }
        }
        return false
    }
}
