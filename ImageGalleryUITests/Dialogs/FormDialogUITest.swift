import XCTest

final class FormDialogUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-short-window", "1", "-uitest-appearance", "light"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_shortcutsDialogOpensAndClosesWithEscape() {
        app.menuBars.menuBarItems[TestCopy.string("settingsHelpLabel")].click()
        let shortcuts = app.menuItems[TestCopy.string("keyboardShortcutsMenu")]
        XCTAssertTrue(shortcuts.waitForExistence(timeout: 3))
        shortcuts.click()
        let title = app.staticTexts["appDialogTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(title.label == TestCopy.string("a11yKeyboardShortcuts") || title.value as? String == TestCopy.string("a11yKeyboardShortcuts"), title.debugDescription)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(title.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_batchRenameValidatesInputAndCancels() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.click()
        app.typeKey("r", modifierFlags: [.command, .shift])
        let field = app.textFields["batchRenameTemplate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let apply = app.buttons["batchRenameApply"]
        XCTAssertFalse(apply.isEnabled)
        assertDialogBounds(apply)
        let emptyHeight = app.sheets.firstMatch.frame.height
        XCTAssertLessThan(emptyHeight, 200)
        captureDesignWindow("rename-empty")
        XCTAssertLessThan(apply.frame.minY - field.frame.maxY, 90)
        // The native sheet focuses its first text field on presentation.
        // Avoid clicking it again: macOS may expose the transient focus view
        // as an interrupting dialog while XCTest is collecting its snapshot.
        app.typeText("/")
        XCTAssertFalse(apply.isEnabled)
        assertDialogBounds(apply)
        let error = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", TestCopy.string("batchRenameTemplateInvalid"), TestCopy.string("batchRenameTemplateInvalid"))).firstMatch
        XCTAssertTrue(error.exists)
        XCTAssertLessThan(field.frame.maxY, error.frame.minY)
        XCTAssertLessThan(error.frame.maxY, apply.frame.minY)
        XCTAssertGreaterThan(app.sheets.firstMatch.frame.height, emptyHeight)
        captureDesignWindow("rename-invalid")
        app.typeKey(.delete, modifierFlags: [])
        app.typeText("photo_{n}")
        XCTAssertEqual(field.value as? String, "photo_{n}")
        XCTAssertTrue(apply.isEnabled)
        assertDialogBounds(apply)
        captureDesignWindow("rename")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 3))
        XCTAssertTrue(cell.exists)
    }

    @MainActor
    func test_smartFolderFormHasTitleAndCreatesFromFilter() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let filter = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filter.waitForExistence(timeout: 10))
        filter.click()
        let rating = app.buttons["filterRating-1"]
        XCTAssertTrue(rating.waitForExistence(timeout: 3))
        rating.click()
        let createSmartFolder = app.buttons["activeFiltersCreateSmartFolder"]
        XCTAssertTrue(createSmartFolder.waitForExistence(timeout: 3))
        createSmartFolder.click()
        let name = app.textFields["smartFolderName"]
        if !name.waitForExistence(timeout: 5) {
            let attachment = XCTAttachment(screenshot: app.windows["ImageGallery.MainWindow"].screenshot())
            attachment.name = "smart-folder-dialog-failure"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail(app.debugDescription)
            return
        }
        let heading = app.staticTexts["appDialogTitle"]
        XCTAssertTrue(heading.exists, "The form should have a visible heading")
        XCTAssertTrue(heading.label == TestCopy.string("sidebarNewSmartFolder") || heading.value as? String == TestCopy.string("sidebarNewSmartFolder"))
        let create = app.buttons["smartFolderCreate"]
        XCTAssertFalse(create.isEnabled)
        name.click()
        name.typeText("Test Smart Folder")
        XCTAssertTrue(create.isEnabled)
        create.click()
        XCTAssertTrue(name.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Test Smart Folder")
        ).firstMatch.waitForExistence(timeout: 5))
    }

}

final class ShortWindowFilterUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-short-window"] }

    @MainActor
    func test_filterClearAndDismissInShortWindow() {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertLessThan(window.frame.height, 600)
        let filter = app.buttons["libraryToolbarFilter"]
        filter.click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["filterMediaKind-image"].click()
        let clear = panel.buttons["activeFiltersClearAll"]
        let save = panel.buttons["activeFiltersCreateSmartFolder"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertTrue(clear.isHittable)
        captureDesignWindow("short-filter")
        clear.click()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 3))
        XCTAssertTrue(save.waitForNonExistence(timeout: 3))
        XCTAssertTrue(panel.exists, "Clearing filters should keep the panel open")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        filter.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["filterMediaKind-image"].click()
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        panel.buttons["libraryFilterClose"].click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        filter.click()
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "Closing the panel must preserve the active filter")
    }

    @MainActor
    func test_filterSaveStaysVisibleAndClickableWhileScrolling() {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertLessThan(window.frame.height, 600, "The test must actually use a short window")
        app.buttons["libraryToolbarFilter"].click()
        let rating = app.buttons["filterRating-1"]
        XCTAssertTrue(rating.waitForExistence(timeout: 5))
        rating.click()
        let moreOptions = app.buttons["filterMoreOptions"]
        XCTAssertTrue(moreOptions.waitForExistence(timeout: 5))
        moreOptions.click()
        // Without a footer, a single rating fits. Include the mixed-type hint
        // and document format controls to exercise an overflowing panel.
        app.buttons["filterMediaKind-image"].click()
        app.buttons["filterMediaKind-document"].click()
        XCTAssertTrue(app.staticTexts["filterMultipleTypesHint"].waitForExistence(timeout: 3))
        captureDesignWindow("filter-expanded")
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let save = app.buttons["activeFiltersCreateSmartFolder"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(save.isHittable)
        XCTAssertTrue(panel.frame.contains(save.frame))
        XCTAssertLessThan(save.frame.maxY, panel.scrollViews.firstMatch.frame.minY + 1)
        let originalY = save.frame.minY
        let ratingY = rating.frame.minY
        panel.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: 200)
        XCTAssertGreaterThan(abs(rating.frame.minY - ratingY), 1, "The filter content must actually scroll")
        XCTAssertEqual(save.frame.minY, originalY, accuracy: 1)
        XCTAssertTrue(save.isHittable)
        save.click()
        let name = app.textFields["smartFolderName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(name.waitForNonExistence(timeout: 3))
    }
}

final class RenamePreviewUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1", "-uitest-appearance", "dark"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func test_renameExpandsForThreePreviewsAndCollisionWarning() {
        let third = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", "import-fixture-3.png")
        ).firstMatch
        XCTAssertTrue(third.waitForExistence(timeout: 10))
        firstPhotoCell().click()
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("r", modifierFlags: [.command, .shift])
        let field = app.textFields["batchRenameTemplate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let apply = app.buttons["batchRenameApply"]
        let initialGap = apply.frame.minY - field.frame.maxY
        app.typeText("same")
        XCTAssertTrue(app.staticTexts[TestCopy.string("batchRenamePreviewTitle")].waitForExistence(timeout: 4))
        XCTAssertGreaterThan(apply.frame.minY - field.frame.maxY, initialGap + 60)
        XCTAssertTrue(apply.isHittable)
        assertDialogBounds(apply)
        captureDesignWindow("rename-collision")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))
    }
}
