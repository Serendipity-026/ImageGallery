import XCTest

final class GridDesktopInteractionTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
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

        captureDesignWindow("grid-minimum-selection")
        clickGridBlankArea()
        XCTAssertEqual(selectedCellCount, 0, "Clicking empty grid space should clear selection")

        dragMarqueeAcrossFixtureCells(from: third, through: first)
        XCTAssertEqual(
            selectedCellCount,
            3,
            """
            Marquee selection should select every intersected item. \
            grid=\(app.scrollViews["nativePhotoGrid"].frame) \
            first=\(first.frame) third=\(third.frame)
            """
        )

        first.click()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(second.isSelected, "Right Arrow should move the native grid selection")
        XCTAssertTrue(
            (second.value as? String)?.contains(TestCopy.string("a11yPhotoKeyboardFocused")) == true,
            "Keyboard navigation should publish a distinct focus state"
        )
    }

    @MainActor
    private var photoCells: XCUIElementQuery {
        app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
    }

    @MainActor
    private var selectedCellCount: Int {
        photoCells.matching(NSPredicate(format: "selected == true")).count
    }

    @MainActor
    private func waitForPhotoCells(_ cells: XCUIElementQuery, count: Int) -> Int {
        let predicate = NSPredicate(format: "count == %d", count)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: cells)
        _ = XCTWaiter.wait(for: [expectation], timeout: 10)
        return cells.count
    }

    @MainActor
    private func clickGridBlankArea() {
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 3))
        grid.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.88)).click()
    }

    @MainActor
    private func dragMarqueeAcrossFixtureCells(from last: XCUIElement, through first: XCUIElement) {
        // A box from empty space below the row to the top-left of the grid
        // intersects every thumbnail in the short fixture row.
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 3))
        XCTAssertTrue(first.exists)
        XCTAssertTrue(last.exists)
        // XCUITest's synthesized press-and-drag re-resolves AX frames between
        // interpolated events and silently drops the whole stream when SwiftUI
        // refreshes mid-gesture; direct CGEventPost from the runner is dropped
        // too (only testmanagerd holds the injection entitlement). The app's
        // debug-only bridge replays the same gesture as native NSEvents through
        // NSApp.sendEvent, so the real responder chain and marquee policy run.
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("com.iridescent.ImageGallery.uitestMarqueeRequest"),
            object: "0.88,0.88 0.06,0.02",
            deliverImmediately: true
        )
        // The final selection reaches the accessibility tree asynchronously.
        let selected = NSPredicate(format: "count == 3")
        wait(
            for: [XCTNSPredicateExpectation(predicate: selected, object: photoCells)],
            timeout: 5
        )
    }
}
