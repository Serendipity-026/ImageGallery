import XCTest

final class GridDesktopInteractionTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_gridMatchesDesktopSelectionAndKeyboardConventions() throws {
        let cells = photoCells
        // LazyVGrid only publishes visible cells to Accessibility. Normalize
        // the thumbnail preset before asserting a three-item desktop selection
        // range so the test remains independent of the user's default preset.
        for _ in 0..<4 {
            app.typeKey("-", modifierFlags: [.command])
        }
        XCTAssertEqual(waitForPhotoCells(cells, count: 3), 3)
        let first = cells.matching(NSPredicate(format: "label == 'import-fixture-1.png'")).firstMatch
        let second = cells.matching(NSPredicate(format: "label == 'import-fixture-2.png'")).firstMatch
        let third = cells.matching(NSPredicate(format: "label == 'import-fixture-3.png'")).firstMatch

        first.click()
        XCTAssertTrue(first.isSelected)
        XCTAssertEqual(selectedCellCount, 1)

        XCUIElement.perform(withKeyModifiers: [.command]) {
            third.click()
        }
        XCTAssertTrue(first.isSelected)
        XCTAssertTrue(third.isSelected)
        XCTAssertEqual(selectedCellCount, 2, "Command-click should toggle without replacing")

        first.click()
        XCUIElement.perform(withKeyModifiers: [.shift]) {
            third.click()
        }
        XCTAssertEqual(selectedCellCount, 3, "Shift-click should select a contiguous range")

        clickGridBlankArea()
        XCTAssertEqual(selectedCellCount, 0, "Clicking empty grid space should clear selection")

        dragMarqueeAcrossFixtureCells(from: third, through: first)
        XCTAssertEqual(selectedCellCount, 3, "Marquee selection should select every intersected item")

        first.click()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(second.isSelected, "Right Arrow should move the native grid selection")
        XCTAssertTrue(
            (second.value as? String)?.contains("键盘焦点") == true,
            "Keyboard navigation should publish a distinct focus state"
        )
    }

    private var photoCells: XCUIElementQuery {
        app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
    }

    private var selectedCellCount: Int {
        photoCells.matching(NSPredicate(format: "selected == true")).count
    }

    private func waitForPhotoCells(_ cells: XCUIElementQuery, count: Int) -> Int {
        let predicate = NSPredicate(format: "count == %d", count)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: cells)
        _ = XCTWaiter.wait(for: [expectation], timeout: 10)
        return cells.count
    }

    private func clickGridBlankArea() {
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 3))
        grid.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.88)).click()
    }

    private func dragMarqueeAcrossFixtureCells(from last: XCUIElement, through first: XCUIElement) {
        let grid = app.scrollViews["nativePhotoGrid"]
        let start = grid.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.88))
        let destination = first.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.35))
        XCTAssertTrue(last.exists)
        start.press(forDuration: 0.1, thenDragTo: destination)
    }
}
