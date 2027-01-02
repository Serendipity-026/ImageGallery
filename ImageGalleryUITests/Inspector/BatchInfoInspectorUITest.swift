import XCTest

final class BatchInfoInspectorUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func test_multipleSelectionOpensAnInWindowBatchInspectorDrawer() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        XCTAssertFalse(app.groups["librarySelectionContextBar"].exists,
                       "The Library should not add a selection-status bar above the grid")

        let selectionAttachment = XCTAttachment(screenshot: app.screenshot())
        selectionAttachment.name = "library-multi-selection-without-context-bar"
        selectionAttachment.lifetime = .keepAlways
        add(selectionAttachment)

        let infoButton = app.buttons["libraryToolbarSelectionInfo"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 3),
                      "The selection cluster should expose batch info once several photos are selected")
        infoButton.click()

        let inspector = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        XCTAssertFalse(app.dialogs["ImageGallery.BatchPhotoInspector"].exists,
                       "Batch details should remain in the Library window")
        XCTAssertTrue(inspector.staticTexts[TestCopy.string("batchInfoTitle")].exists)
        XCTAssertTrue(inspector.staticTexts[TestCopy.format("inspectorSelectedMaterials", 3)].exists)

        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.exists)
        XCTAssertLessThanOrEqual(
            grid.frame.maxX,
            inspector.frame.minX,
            "The batch drawer must reserve space instead of covering the Library grid"
        )

        let color = inspector.descendants(matching: .any)["batchPhotoInfoColorLabel"]
        XCTAssertTrue(color.waitForExistence(timeout: 3))
        let frame = color.frame
        XCTAssertEqual(color.value as? String, TestCopy.string("colorLabelNone"))
        color.hover()
        captureDesignWindow("feedback-color-hover")
        color.click()
        let blue = app.menuItems[TestCopy.string("colorLabelBlue")]
        XCTAssertTrue(blue.waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(blue.waitForNonExistence(timeout: 3))
        XCTAssertTrue(infoButton.isSelected)
        XCTAssertEqual(color.value as? String, TestCopy.string("colorLabelNone"))
        XCTAssertEqual(color.frame, frame)
        firstPhotoCell().hover()
        captureDesignWindow("type-batch")
        attachBaselineScreenshot(of: inspector, named: "batch-info-inspector-multi-selection")
    }

    @MainActor
    func test_escapeClearsTheCurrentBatchWithoutShowingAContextBar() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        XCTAssertFalse(app.groups["librarySelectionContextBar"].exists)
        let infoButton = app.buttons["libraryToolbarSelectionInfo"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 3),
                      "The batch-info control belongs to the selection cluster and must exist")
        XCTAssertTrue(infoButton.isEnabled, "Selecting every photo should enable batch info")
        app.typeKey(.escape, modifierFlags: [])

        XCTAssertFalse(infoButton.isEnabled,
                       "Escape clears the selection, so batch info must disable again")
    }
}
