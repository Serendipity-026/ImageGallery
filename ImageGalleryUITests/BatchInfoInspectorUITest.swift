import XCTest

final class BatchInfoInspectorUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_multipleSelectionOpensAnInWindowBatchInspectorDrawer() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        XCTAssertFalse(app.groups["librarySelectionContextBar"].exists,
                       "The Library should not add a selection-status bar above the grid")

        let selectionAttachment = XCTAttachment(screenshot: app.screenshot())
        selectionAttachment.name = "library-multi-selection-without-context-bar"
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

    func test_escapeClearsTheCurrentBatchWithoutShowingAContextBar() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        XCTAssertFalse(app.groups["librarySelectionContextBar"].exists)
        XCTAssertTrue(app.buttons["libraryToolbarInfo"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])

        XCTAssertFalse(app.buttons["libraryToolbarInfo"].isEnabled)
    }
}
