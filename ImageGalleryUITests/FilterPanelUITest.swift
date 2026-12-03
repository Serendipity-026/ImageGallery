import XCTest

/// R1 guardrail for the filter inspector: the panel header must expose the
/// same quiet close affordance as the other inspectors, Escape must dismiss
/// the panel in both inline and compact presentations, and filtering must
/// still round-trip through the existing state model.
final class FilterPanelUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_filterPanelFiltersThenClosesWithEscapeAndCloseButton() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))

        let filterButton = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.click()

        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(panel.staticTexts["筛选"].waitForExistence(timeout: 2))

        XCTAssertFalse(
            panel.buttons["完成"].exists,
            "R1 replaces the Done button with the shared inspector close control"
        )

        let minimumOneStar = panel.buttons["filterRating-1"]
        XCTAssertTrue(minimumOneStar.waitForExistence(timeout: 3))
        minimumOneStar.click()

        let activeChip = panel.descendants(matching: .any)["filterActiveChip-rating"]
        XCTAssertTrue(activeChip.waitForExistence(timeout: 3))

        let clearAll = panel.buttons["activeFiltersClearAll"]
        XCTAssertTrue(clearAll.waitForExistence(timeout: 3))
        clearAll.click()
        XCTAssertTrue(clearAll.waitForNonExistence(timeout: 3))
        XCTAssertTrue(activeChip.waitForNonExistence(timeout: 3))

        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(
            panel.waitForNonExistence(timeout: 3),
            "Escape must dismiss the filter inspector without clicking the window"
        )

        filterButton.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))

        let closeButton = panel.buttons["libraryFilterClose"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 3))
        XCTAssertEqual(closeButton.label, "关闭筛选")
        attachBaselineScreenshot(of: panel, named: "filter-panel-r1")
        closeButton.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
    }
}
