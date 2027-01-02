import XCTest

final class PanelContinuityUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 60 }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (makeFallbackFixturePNG(scale: 0.25), "png") }

    private struct Row {
        let ids: [String]
        let offset: CGFloat
        let width: CGFloat
    }

    @MainActor
    private func row(_ stage: String) throws -> Row {
        let grid = try app.scrollViews["nativePhotoGrid"].snapshot()
        func cells(_ node: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
            if node.identifier.hasPrefix("photoCell-") { return [node] }
            return node.children.flatMap(cells)
        }
        let visible = cells(grid).filter { grid.frame.contains($0.frame) && !$0.frame.isEmpty }
        let top = try XCTUnwrap(visible.map { $0.frame.minY }.min())
        let first = visible.filter { abs($0.frame.minY - top) < 1 }.sorted { $0.frame.minX < $1.frame.minX }
        let result = Row(ids: first.map(\.identifier), offset: top - grid.frame.minY, width: first[0].frame.width)
        print("DS072|\(stage)|\(first.map(\.label))|\(result.offset)|\(result.width)")
        return result
    }

    @MainActor
    func test_scrolledLibrarySurvivesPanelCycles() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 15))
        let grid = app.scrollViews["nativePhotoGrid"]
        let initial = try row("initial")
        grid.scroll(byDeltaX: 0, deltaY: 310)
        let original = try row("scrolled")
        XCTAssertNotEqual(initial.ids, original.ids)
        let cell = app.groups[try XCTUnwrap(original.ids.first)]
        cell.click()
        captureDesignWindow("grid-anchor")
        let search = app.searchFields["libraryToolbarSearch"]
        let filter = app.buttons["libraryToolbarFilter"]
        let inspector = app.descendants(matching: .any)["libraryFilterInspector"]
        for pass in 1...2 {
            filter.click()
            XCTAssertTrue(inspector.waitForExistence(timeout: 4))
            let open = try row("filter-\(pass)")
            XCTAssertEqual(original.ids, open.ids)
            if pass == 1 { captureDesignWindow("grid-filter") }
            app.typeKey("f", modifierFlags: .command)
            XCTAssertTrue(search.waitForExistence(timeout: 4))
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(search.waitForNonExistence(timeout: 4))
            XCTAssertTrue(inspector.exists)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(inspector.waitForNonExistence(timeout: 4))
            let restored = try row("closed-\(pass)")
            XCTAssertEqual(restored.ids, original.ids)
            XCTAssertEqual(restored.offset, original.offset, accuracy: 1)
            XCTAssertEqual(restored.width, original.width, accuracy: 1)
            XCTAssertTrue(cell.isSelected)
        }
        captureDesignWindow("grid-restored")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(app.groups[try XCTUnwrap(original.ids.dropFirst().first)].isSelected)
    }

    @MainActor
    func test_searchDismissalReturnsArrowKeysToGrid() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 15))
        let ids = try row("search").ids
        app.groups[try XCTUnwrap(ids.first)].click()
        let search = app.searchFields["libraryToolbarSearch"]
        for pass in 0..<2 {
            app.typeKey("f", modifierFlags: .command)
            XCTAssertTrue(search.waitForExistence(timeout: 4))
            app.typeText("fixture")
            XCTAssertEqual(search.value as? String, "fixture")
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertEqual(search.value as? String, "")
            if pass == 0 {
                app.typeKey(.escape, modifierFlags: [])
            } else {
                app.buttons["libraryToolbarSearchButton"].click()
            }
            XCTAssertTrue(search.waitForNonExistence(timeout: 4))
            app.typeKey(.rightArrow, modifierFlags: [])
            XCTAssertTrue(app.groups[try XCTUnwrap(ids.dropFirst(pass + 1).first)].isSelected)
        }
    }

    @MainActor
    func test_userScrollWhileFilteringReplacesOldAnchor() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 15))
        let grid = app.scrollViews["nativePhotoGrid"]
        grid.scroll(byDeltaX: 0, deltaY: 310)
        let original = try row("before-user-scroll")
        let filter = app.buttons["libraryToolbarFilter"]
        filter.click()
        let inspector = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 4))
        grid.scroll(byDeltaX: 0, deltaY: 250)
        let moved = try row("user-scroll")
        XCTAssertNotEqual(moved.ids, original.ids)
        filter.click()
        XCTAssertTrue(inspector.waitForNonExistence(timeout: 4))
        XCTAssertEqual(try row("after-user-scroll").ids, moved.ids)
    }

    @MainActor
    func test_bottomReturnsAfterFilterClampsViewport() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 15))
        app.scrollViews["nativePhotoGrid"].scroll(byDeltaX: 0, deltaY: 5000)
        let bottom = try row("bottom")
        let filter = app.buttons["libraryToolbarFilter"]
        let inspector = app.descendants(matching: .any)["libraryFilterInspector"]
        filter.click()
        XCTAssertTrue(inspector.waitForExistence(timeout: 4))
        XCTAssertEqual(try row("compressed").ids.count, bottom.ids.count)
        filter.click()
        XCTAssertTrue(inspector.waitForNonExistence(timeout: 4))
        let restored = try row("expanded")
        XCTAssertEqual(restored.ids, bottom.ids)
        XCTAssertEqual(restored.offset, bottom.offset, accuracy: 1)
    }
}

final class InspectorScrollUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-short-window", "1"] }

    @MainActor
    func test_drawerReplacementMaintainsSelectionAndReturnsGridWidth() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let grid = app.scrollViews["nativePhotoGrid"]
        let width = grid.frame.width
        app.typeKey("a", modifierFlags: .command)
        let filter = app.buttons["libraryToolbarFilter"]
        let info = app.buttons["libraryToolbarSelectionInfo"]
        let filters = app.descendants(matching: .any)["libraryFilterInspector"]
        let batch = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        for pass in 0..<2 {
            filter.click()
            XCTAssertTrue(filters.waitForExistence(timeout: 3))
            XCTAssertTrue(batch.waitForNonExistence(timeout: 3))
            XCTAssertTrue(filter.isSelected)
            XCTAssertFalse(info.isSelected)
            XCTAssertLessThan(grid.frame.width, width)
            if pass == 0 { captureDesignWindow("motion-filter") }
            info.click()
            XCTAssertTrue(batch.waitForExistence(timeout: 3))
            XCTAssertTrue(filters.waitForNonExistence(timeout: 3))
            XCTAssertFalse(filter.isSelected)
            XCTAssertTrue(info.isSelected)
            XCTAssertTrue(app.staticTexts[TestCopy.format("inspectorSelectedMaterials", 3)].exists)
            XCTAssertLessThan(grid.frame.width, width)
        }
        captureDesignWindow("motion-batch")
        app.buttons["batchPhotoInfoInspectorClose"].click()
        XCTAssertTrue(batch.waitForNonExistence(timeout: 3))
        XCTAssertEqual(grid.frame.width, width, accuracy: 1)
        XCTAssertTrue(firstPhotoCell().isSelected)
    }

    @MainActor
    func test_filterReopensAtExpandedSection() {
        let filter = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filter.waitForExistence(timeout: 5))
        filter.click()
        let more = app.buttons["filterMoreOptions"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.click()
        app.buttons["filterMediaKind-image"].click()
        app.buttons["filterMediaKind-document"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let originalY = more.frame.minY
        panel.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: 200)
        captureDesignWindow("filter-scrolled")
        let y = more.frame.minY
        XCTAssertGreaterThan(abs(y - originalY), 1)
        filter.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
        filter.click()
        XCTAssertTrue(more.waitForExistence(timeout: 4))
        XCTAssertTrue(more.isSelected)
        print("DS072 filter y", originalY, y, more.frame.minY)
        captureDesignWindow("filter-reopened")
        XCTAssertEqual(more.frame.minY, y, accuracy: 1)
    }

    @MainActor
    func test_detailsRestoreScrollAndReleaseNoteEditor() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let toggle = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        toggle.click()
        let rating = app.buttons["photoInfoRating-3"]
        XCTAssertTrue(rating.waitForExistence(timeout: 4))
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        let scroll = panel.scrollViews.firstMatch
        let y = rating.frame.minY
        scroll.scroll(byDeltaX: 0, deltaY: 160)
        let moved = rating.frame.minY
        XCTAssertGreaterThan(abs(moved - y), 1)
        toggle.click()
        XCTAssertTrue(rating.waitForNonExistence(timeout: 4))
        toggle.click()
        XCTAssertTrue(rating.waitForExistence(timeout: 4))
        print("DS072 details y", y, moved, rating.frame.minY)
        XCTAssertEqual(rating.frame.minY, moved, accuracy: 1)
        captureDesignWindow("details-reopened")
        scroll.scroll(byDeltaX: 0, deltaY: -500)
        let note = app.descendants(matching: .any)["photoInfoNoteEditor"]
        note.click()
        app.typeText("复核")
        toggle.click()
        XCTAssertTrue(rating.waitForNonExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.scrollViews["nativePhotoGrid"].waitForExistence(timeout: 5))
    }
}
