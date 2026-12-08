import XCTest

/// Guardrail for the compact filter inspector: filters apply live without a
/// chip row, the header exposes the shared inspector close affordance, and
/// Escape dismisses the panel in both inline and compact presentations.
final class FilterPanelUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_filterResizeControlAndFilterRemainAvailableAfterReopening() {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        if sidebar.exists {
            app.buttons["mainSidebarToggleButton"].click()
            XCTAssertTrue(sidebar.waitForNonExistence(timeout: 5))
        }
        let filterButton = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.click()

        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let handle = app.descendants(matching: .any)["filterInspectorResizeHandle"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(handle.waitForExistence(timeout: 5))
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["nativePhotoGrid"].frame.intersects(photo.frame))

        panel.buttons["filterMediaKind-image"].click()
        XCTAssertTrue(panel.buttons["activeFiltersClearAll"].waitForExistence(timeout: 3))
        panel.buttons["libraryFilterClose"].click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        filterButton.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(handle.waitForExistence(timeout: 3))
        XCTAssertTrue(panel.buttons["activeFiltersClearAll"].exists, "Reopening must preserve the filter")
    }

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
            "The filter inspector uses the shared close control instead of Done"
        )

        let minimumOneStar = panel.buttons["filterRating-1"]
        XCTAssertTrue(minimumOneStar.waitForExistence(timeout: 3))
        minimumOneStar.click()

        let clearAll = panel.buttons["activeFiltersClearAll"]
        XCTAssertTrue(clearAll.waitForExistence(timeout: 3))
        clearAll.click()
        XCTAssertTrue(clearAll.waitForNonExistence(timeout: 3))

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
        attachBaselineScreenshot(of: panel, named: "filter-panel-v2")
        closeButton.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
    }
}
