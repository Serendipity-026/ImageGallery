import XCTest

final class EmptyImportGuidanceUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_importOpensPickerAndCancelKeepsEntry() {
        let start = app.buttons[TestCopy.string("importAction")]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyNoPhotosYet")].exists)
        XCTAssertTrue(app.staticTexts[TestCopy.string("hintStartImport")].exists)
        XCTAssertEqual(app.buttons[TestCopy.string("sidebarAllMedia")].firstMatch.value as? String, "0")
        captureDesignWindow("default-empty")
        start.click()
        let cancel = app.buttons[TestCopy.string("cancel")].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 4))
        XCTAssertTrue(start.isHittable)
    }
}

final class EmptyResultsGuidanceUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1"] }

    @MainActor
    private func applyRating() {
        app.buttons["libraryToolbarFilter"].click()
        let rating = app.buttons["filterRating-1"]
        XCTAssertTrue(rating.waitForExistence(timeout: 4))
        rating.click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(rating.waitForNonExistence(timeout: 4))
    }

    @MainActor
    private func search() {
        app.typeKey("f", modifierFlags: .command)
        let field = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        app.typeText("absent-ds092")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))
    }

    @MainActor
    private func check(_ title: String, _ name: String, search: Bool, filter: Bool) {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        let hint = search
            ? (filter ? TestCopy.string("hintSearchAndFilterAdjust") : TestCopy.string("hintSearchOther"))
            : TestCopy.string("hintFilterAdjust")
        XCTAssertTrue(app.staticTexts[hint].exists)
        XCTAssertEqual(app.buttons[TestCopy.string("clearSearch")].firstMatch.exists, search)
        XCTAssertEqual(app.buttons[TestCopy.string("activeFiltersClear")].firstMatch.exists, filter)
        XCTAssertFalse(app.buttons[TestCopy.string("importAction")].exists)
        captureDesignWindow("guidance-" + name)
    }

    @MainActor
    func test_clearOnlyTheChosenConstraint() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let id = cell.identifier
        app.buttons["sidebar-media-image"].click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 4))
        applyRating()
        check(TestCopy.string("emptyNoMatchFilter"), "filter", search: false, filter: true)
        search()
        check(TestCopy.string("emptyNoMatchCombined"), "combined", search: true, filter: true)
        app.buttons[TestCopy.string("activeFiltersClear")].firstMatch.click()
        check(TestCopy.string("emptyNoMatchSearch"), "search", search: true, filter: false)
        app.buttons[TestCopy.string("clearSearch")].firstMatch.click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 5))

        search()
        applyRating()
        check(TestCopy.string("emptyNoMatchCombined"), "combined-reverse", search: true, filter: true)
        app.buttons[TestCopy.string("clearSearch")].firstMatch.click()
        check(TestCopy.string("emptyNoMatchFilter"), "filter-retained", search: false, filter: true)
        app.buttons[TestCopy.string("activeFiltersClear")].firstMatch.click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyNoMatchFilter")].waitForNonExistence(timeout: 3))
        captureDesignWindow("guidance-restored")
        let grid = app.scrollViews["nativePhotoGrid"]
        let restored = grid.groups.matching(NSPredicate(format: "identifier == %@ AND label != ''", id)).firstMatch
        print("DS092|grid=\(grid.frame)|cell=\(restored.frame)|selectedScope=\(app.buttons["sidebar-media-image"].isSelected)")
        // A single thumbnail can extend below the short window. Click its
        // visible portion without asking XCTest to scroll the whole cell in.
        let visible = grid.frame.intersection(restored.frame)
        XCTAssertFalse(visible.isEmpty)
        grid.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: visible.midX - grid.frame.minX, dy: visible.midY - grid.frame.minY
        )).click()
        XCTAssertTrue(restored.isSelected)
        XCTAssertTrue(app.buttons["sidebar-media-image"].isSelected)
    }
}
