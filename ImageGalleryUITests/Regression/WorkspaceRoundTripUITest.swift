import XCTest

/// Unlike a three-item fixture, a long library reveals offscreen selections.
final class WorkspaceRoundTripUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 60 }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (makeFallbackFixturePNG(scale: 0.25), "png") }

    @MainActor
    func test_deepSelectionRemainsVisibleAcrossPresentations() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        let grid = app.scrollViews["nativePhotoGrid"]
        grid.scroll(byDeltaX: 0, deltaY: 1200)
        grid.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.36)).click()
        captureDesignWindow("audit-grid")
        // A recycled AX query can resolve to a neighboring cell. Read the
        // identifier, label and selection flag from one immutable tree.
        func selectedCell(_ node: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if node.identifier.hasPrefix("photoCell-"), node.isSelected { return node }
            for child in node.children {
                if let found = selectedCell(child) { return found }
            }
            return nil
        }
        let target = try XCTUnwrap(selectedCell(grid.snapshot()))
        print("Selected item: \(target.label)")
        let mode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        mode.click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        XCTAssertTrue(table.waitForExistence(timeout: 5))
        let selected = table.descendants(matching: .outlineRow).matching(NSPredicate(format: "selected == true")).firstMatch
        XCTAssertTrue(selected.waitForExistence(timeout: 4))
        captureDesignWindow("audit-list")
        let size = selected.staticTexts["listFileSize"]
        XCTAssertTrue(size.isHittable, "Selected row for \(target.label) is offscreen")
        let y = size.frame.midY
        app.typeKey(.return, modifierFlags: [])
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        let title = app.windows["ImageGallery.MainWindow"].title
        captureDesignWindow("audit-viewer")
        XCTAssertTrue(title.contains(target.label), title)
        back.click()
        XCTAssertTrue(table.waitForExistence(timeout: 5))
        XCTAssertTrue(size.isHittable)
        XCTAssertEqual(size.frame.midY, y, accuracy: 1)
        mode.click()
        app.menuItems[TestCopy.string("layoutModeSquareFit")].click()
        XCTAssertTrue(grid.waitForExistence(timeout: 5))
        captureDesignWindow("audit-grid-remounted")
        let restored = try XCTUnwrap(selectedCell(grid.snapshot()))
        XCTAssertEqual(restored.identifier, target.identifier)
        print("Workspace return: \(target.frame) -> \(restored.frame)")
        XCTAssertEqual(restored.frame.minY, target.frame.minY, accuracy: 1)
        XCTAssertTrue(grid.frame.contains(restored.frame) && !restored.frame.isEmpty)
        app.typeKey(.rightArrow, modifierFlags: [])
        let next = try XCTUnwrap(selectedCell(grid.snapshot()))
        XCTAssertNotEqual(next.identifier, target.identifier)
        XCTAssertTrue(grid.frame.intersects(next.frame))
    }
}
