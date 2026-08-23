import XCTest

final class BatchInfoInspectorUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_multipleSelectionOpensAnInWindowBatchInspectorDrawer() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        let selectionContext = app.groups["librarySelectionContextBar"]
        XCTAssertTrue(selectionContext.waitForExistence(timeout: 3))
        XCTAssertTrue(selectionContext.staticTexts["已选 3 张"].exists)

        let selectionAttachment = XCTAttachment(screenshot: app.screenshot())
        selectionAttachment.name = "library-selection-context-bar"
        selectionAttachment.lifetime = .keepAlways
        add(selectionAttachment)

        let infoButton = app.buttons["libraryToolbarInfo"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 3))
        infoButton.click()

        let inspector = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        XCTAssertFalse(app.dialogs["ImageGallery.BatchPhotoInspector"].exists,
                       "Batch details should remain in the Library window")
        XCTAssertTrue(inspector.staticTexts["批量信息"].exists)
        XCTAssertTrue(inspector.staticTexts["已选 3 张"].exists)

        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.exists)
        XCTAssertLessThanOrEqual(
            grid.frame.maxX,
            inspector.frame.minX,
            "The batch drawer must reserve space instead of covering the Library grid"
        )

        let attachment = XCTAttachment(screenshot: inspector.screenshot())
        attachment.name = "batch-info-inspector-multi-selection"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func test_selectionContextBarClearsTheCurrentBatch() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        let selectionContext = app.groups["librarySelectionContextBar"]
        XCTAssertTrue(selectionContext.waitForExistence(timeout: 3))

        let clearButton = app.buttons["librarySelectionClear"]
        XCTAssertTrue(clearButton.exists)
        clearButton.click()

        XCTAssertFalse(selectionContext.waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["libraryToolbarInfo"].isEnabled)
    }
}
