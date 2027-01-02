import XCTest

/// NP-307: a sidebar transition must resize the existing grid items instead
/// of recreating the grid and recalculating a different column count.
final class SidebarGridResizeTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_wideGridRecoversAfterNarrowRelaunch() throws {
        let arguments = app.launchArguments
        let window = app.windows["ImageGallery.MainWindow"]
        let grid = app.scrollViews["nativePhotoGrid"]
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 8))
        let wideWidth = window.frame.width
        try XCTSkipIf(wideWidth < 1000, "Needs room for a wide reference window")
        let reference = cell.frame.width
        let columns = estimatedColumnCount(grid: grid, cell: cell)
        captureDesignWindow("wide-before")

        app.terminate()
        app.launchArguments = arguments + ["-uitest-narrow-window", "1"]
        app.launch()
        XCTAssertTrue(cell.waitForExistence(timeout: 8))
        XCTAssertEqual(window.frame.width, 690, accuracy: 2)
        XCTAssertLessThan(estimatedColumnCount(grid: grid, cell: cell), columns)
        captureDesignWindow("narrow-between")

        app.terminate()
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(cell.waitForExistence(timeout: 8))
        XCTAssertEqual(window.frame.width, wideWidth, accuracy: 2)
        XCTAssertTrue(waitForCellWidth(cell, near: reference, tolerance: 1))
        XCTAssertEqual(estimatedColumnCount(grid: grid, cell: cell), columns)
        captureDesignWindow("wide-after")
    }

    @MainActor
    func test_settingsSlidersDragAndStep() throws {
        app.typeKey(",", modifierFlags: .command)
        let window = app.windows["ImageGallery.SettingsWindow"]
        XCTAssertTrue(window.buttons[TestCopy.string("settingsCategoryViewing")].waitForExistence(timeout: 5))
        window.buttons[TestCopy.string("settingsCategoryViewing")].click()
        let spacing = window.sliders["settingsThumbnailSpacingSlider"]
        XCTAssertTrue(spacing.waitForExistence(timeout: 4))
        let radius = window.sliders["settingsThumbnailCornerRadiusSlider"]
        XCTAssertTrue(spacing.isEnabled)
        let start = spacing.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.click()
        XCTAssertEqual((spacing.value as? NSNumber)?.doubleValue, 9)
        start.click(forDuration: 0.15, thenDragTo: spacing.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)))
        XCTAssertEqual((spacing.value as? NSNumber)?.doubleValue, 16)
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertEqual((spacing.value as? NSNumber)?.doubleValue, 15)
        radius.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        app.typeKey(.home, modifierFlags: [])
        XCTAssertEqual((radius.value as? NSNumber)?.doubleValue, 0)
        XCTAssertEqual(spacing.frame.height, radius.frame.height)
        XCTAssertEqual(spacing.frame.minX, radius.frame.minX, accuracy: 1)
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "design-slider-settings"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func test_thumbnailSliderStepsOutOfPresetAndStopsAtEndpoints() throws {
        let slider = app.sliders["libraryThumbnailZoomSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        func size() throws -> Double { try XCTUnwrap(slider.value as? NSNumber).doubleValue }
        XCTAssertEqual(try size(), 175)
        app.typeKey(.rightArrow, modifierFlags: [])
        captureDesignWindow("slider-library")
        XCTAssertEqual(try size(), 176)
        app.typeKey(.end, modifierFlags: [])
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertEqual(try size(), 240)
        XCTAssertFalse(app.buttons["libraryToolbarZoomIn"].isEnabled)
        app.typeKey(.home, modifierFlags: [])
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertEqual(try size(), 110)
        XCTAssertFalse(app.buttons["libraryToolbarZoomOut"].isEnabled)
    }

    @MainActor
    func test_thumbnailZoomButtonsMoveBetweenPresets() {
        let slider = app.sliders["libraryThumbnailZoomSlider"]
        let zoomOut = app.buttons["libraryToolbarZoomOut"]
        let zoomIn = app.buttons["libraryToolbarZoomIn"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertTrue(zoomIn.waitForExistence(timeout: 3))
        let initial = String(describing: slider.value)
        zoomIn.click()
        XCTAssertNotEqual(String(describing: slider.value), initial)
        zoomOut.click()
        XCTAssertEqual(String(describing: slider.value), initial)
    }

    @MainActor
    func test_sidebarToolbarButtonTogglesSidebar() {
        let sidebarRow = app.descendants(matching: .any)["sidebar-allPhotos"]
        let sidebarToggle = app.buttons["mainSidebarToggleButton"]
        let viewMode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 5))
        XCTAssertTrue(sidebarToggle.waitForExistence(timeout: 5),
                      "The custom sidebar toolbar button should be present")
        XCTAssertTrue(viewMode.waitForExistence(timeout: 5))

        for _ in 0..<3 {
            sidebarToggle.click()
            XCTAssertTrue(waitForNonexistence(sidebarRow))
            XCTAssertTrue(sidebarToggle.waitForExistence(timeout: 3),
                          "The sidebar button must stay available while the sidebar is hidden")
            XCTAssertTrue(viewMode.exists, "Toolbar actions must remain available when the sidebar is hidden")
            sidebarToggle.click()
            XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))
            XCTAssertTrue(sidebarToggle.waitForExistence(timeout: 3))
            XCTAssertTrue(viewMode.exists, "Toolbar actions must remain available when the sidebar is shown")
        }

        XCTAssertEqual(app.buttons.matching(identifier: "mainSidebarToggleButton").count, 1,
                       "Exactly one custom sidebar toggle should be present")
    }

    @MainActor
    func test_minimumPresetKeepsColumnCountWhenSidebarReturns() {
        let sidebarRow = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))

        // Resolve the 50pt target while the sidebar is hidden. This is the
        // exact order that previously made restoring the sidebar drop columns.
        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(waitForNonexistence(sidebarRow))

        var photoCell = firstPhotoCell()
        XCTAssertTrue(photoCell.waitForExistence(timeout: 5))
        // ThumbnailDensity is a five-step ladder (110 / 142 / 175 / 207 /
        // 240pt), so ⌘- can only descend so far. Zoom out until the ladder
        // stops yielding a smaller cell and treat that as the minimum preset
        // instead of assuming a fixed number of steps.
        var zoomOutSteps = 0
        while zoomOutSteps < 4 {
            let previousWidth = photoCell.frame.width
            app.typeKey("-", modifierFlags: [.command])
            photoCell = firstPhotoCell()
            guard waitForCellWidth(photoCell, lessThan: previousWidth - 0.5) else { break }
            zoomOutSteps += 1
        }
        XCTAssertGreaterThan(zoomOutSteps, 0,
                             "⌘- must reach the minimum thumbnail preset from the default")

        let expandedGrid = app.scrollViews["nativePhotoGrid"]
        let targetColumnCount = estimatedColumnCount(grid: expandedGrid, cell: photoCell)
        XCTAssertGreaterThan(targetColumnCount, 1)

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))
        let compressedGrid = app.scrollViews["nativePhotoGrid"]
        let compressedCell = firstPhotoCell()
        XCTAssertTrue(compressedCell.waitForExistence(timeout: 3))
        XCTAssertTrue(
            waitForColumnCount(
                targetColumnCount,
                grid: compressedGrid,
                cell: compressedCell
            ),
            "Showing the sidebar must compress the 50pt cells without changing the target column count"
        )

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(waitForNonexistence(sidebarRow))
        XCTAssertTrue(
            waitForColumnCount(
                targetColumnCount,
                grid: app.scrollViews["nativePhotoGrid"],
                cell: firstPhotoCell()
            ),
            "Hiding the sidebar again must retain the same target column count"
        )
    }

    @MainActor
    func test_sidebarVisibilityContinuouslyResizesPhotoCell() {
        let sidebarRow = app.descendants(matching: .any)["sidebar-allPhotos"]
        let grid = app.scrollViews["nativePhotoGrid"]
        let photoCell = firstPhotoCell()
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))
        XCTAssertTrue(grid.waitForExistence(timeout: 3))
        XCTAssertTrue(photoCell.waitForExistence(timeout: 5))

        let widthWithSidebar = photoCell.frame.width
        let gridWidthWithSidebar = grid.frame.width
        XCTAssertGreaterThan(widthWithSidebar, 0)

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(waitForNonexistence(sidebarRow))
        let expandedPhotoCell = firstPhotoCell()
        let expandedGrid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(expandedPhotoCell.waitForExistence(timeout: 3))
        XCTAssertTrue(expandedGrid.waitForExistence(timeout: 3))
        let didExpand = waitForCellWidth(expandedPhotoCell, greaterThan: widthWithSidebar + 10)
        XCTAssertTrue(
            didExpand,
            "Hiding the sidebar should enlarge the photo cell (cell \(widthWithSidebar) -> \(expandedPhotoCell.frame.width), grid \(gridWidthWithSidebar) -> \(expandedGrid.frame.width))"
        )
        let widthWithoutSidebar = expandedPhotoCell.frame.width

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))
        let restoredPhotoCell = firstPhotoCell()
        XCTAssertTrue(restoredPhotoCell.waitForExistence(timeout: 3))
        XCTAssertTrue(waitForCellWidth(restoredPhotoCell, near: widthWithSidebar, tolerance: 3),
                      "Restoring the sidebar should return the cell to its prior width")
        XCTAssertGreaterThan(widthWithoutSidebar, restoredPhotoCell.frame.width)
    }

    @MainActor
    func test_wideToolbarSearchOpensAndDismisses() {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 3))
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        photo.click()

        let searchButton = app.buttons["libraryToolbarSearchButton"]
        if !searchButton.waitForExistence(timeout: 1) {
            let zoom = window.buttons[XCUIIdentifierZoomWindow]
            if zoom.exists { zoom.click() }
        }
        XCTAssertTrue(searchButton.waitForExistence(timeout: 3),
                      "Search must be visible in the wide library toolbar state")
        searchButton.click()
        let search = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])

        XCTAssertTrue(search.waitForNonExistence(timeout: 3))
    }

    @MainActor
    private func waitForNonexistence(_ element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }

    @MainActor
    private func waitForCellWidth(_ element: XCUIElement, greaterThan width: CGFloat) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in element.frame.width > width },
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }

    @MainActor
    private func waitForCellWidth(_ element: XCUIElement, lessThan width: CGFloat) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in element.frame.width < width },
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }

    @MainActor
    private func waitForCellWidth(_ element: XCUIElement, near width: CGFloat, tolerance: CGFloat) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in abs(element.frame.width - width) <= tolerance },
            object: element
        )
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }

    @MainActor
    private func waitForColumnCount(
        _ expected: Int,
        grid: XCUIElement,
        cell: XCUIElement
    ) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
                self.estimatedColumnCount(grid: grid, cell: cell) == expected
            },
            object: grid
        )
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }

    @MainActor
    private func estimatedColumnCount(grid: XCUIElement, cell: XCUIElement) -> Int {
        let spacing: CGFloat = 4
        let horizontalInsets: CGFloat = 2 * 20
        let usableWidth = max(1, grid.frame.width - horizontalInsets)
        return max(1, Int(round((usableWidth + spacing) / (cell.frame.width + spacing))))
    }
}

/// Constrain both dimensions at launch. A drag near a display edge may be
/// consumed by the grid without changing the window at all.
final class NarrowLibraryWindowTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1"] }

    @MainActor
    func test_windowMinimumSizeKeepsThumbnailContentVisible() {
        let window = app.windows["ImageGallery.MainWindow"]
        let sidebarRow = app.descendants(matching: .any)["sidebar-allPhotos"]
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(window.waitForExistence(timeout: 3))
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 3))
        XCTAssertTrue(grid.waitForExistence(timeout: 3))

        assertNarrow(window)
        assertUsableGrid(grid, context: "sidebar shown")
        captureDesignWindow("narrow")

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(sidebarRow.waitForNonExistence(timeout: 3))
        assertNarrow(window)
        assertUsableGrid(grid, context: "sidebar hidden")
        captureDesignWindow("narrow-hidden")
    }

    @MainActor
    func test_returnFromViewerDetailsRestoresNarrowLibraryGeometry() throws {
        let window = app.windows["ImageGallery.MainWindow"]
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 8))
        cell.click()
        assertNarrow(window)
        let original = cell.frame
        let identifier = cell.identifier
        cell.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let details = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(details.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(details.waitForNonExistence(timeout: 3))
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.exists)
        back.click()

        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        // Resolve a fresh hierarchy after SwiftUI replaces the Viewer.
        // A cached XCUIElement can still point at the detached grid view.
        XCTAssertTrue(app.descendants(matching: .any)["sidebar-allPhotos"].waitForExistence(timeout: 3))
        let snapshot = try window.snapshot()
        func thumbnail(in element: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if element.identifier == identifier && !element.frame.isEmpty { return element }
            for child in element.children {
                if let match = thumbnail(in: child) { return match }
            }
            return nil
        }
        let returned = try XCTUnwrap(thumbnail(in: snapshot))
        XCTAssertTrue(returned.isSelected)

        assertNarrow(window)
        XCTAssertEqual(returned.frame.minX, original.minX, accuracy: 1)
        XCTAssertEqual(returned.frame.minY, original.minY, accuracy: 1)
        XCTAssertEqual(returned.frame.width, original.width, accuracy: 1)
        XCTAssertEqual(returned.frame.height, original.height, accuracy: 1)
    }

    @MainActor
    func test_toolbarSearchAndMoreRemainUsableAcrossMinimumWidth() {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 3))
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 5))
        assertNarrow(window)
        let searchButton = app.buttons["libraryToolbarSearchButton"]
        // The library toolbar carries no dedicated More menu: low-frequency
        // actions live in the menu bar, and AppKit folds surplus toolbar items
        // into its own overflow control. What must never happen is losing
        // every route to the toolbar actions.
        let viewMode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        let nativeOverflow = app.popUpButtons[TestSystemCopy.moreToolbarItems.text]
        XCTAssertTrue(
            viewMode.exists || nativeOverflow.exists,
            "Toolbar actions must stay reachable directly or through the native overflow"
        )
        if nativeOverflow.exists {
            nativeOverflow.click()
            XCTAssertTrue(
                app.menuItems.firstMatch.waitForExistence(timeout: 2),
                "The native overflow must expose the folded toolbar actions"
            )
            app.typeKey(.escape, modifierFlags: [])
        }
        XCTAssertTrue(searchButton.exists || nativeOverflow.exists,
                      "Search must remain available in the toolbar or its overflow")
    }

    @MainActor
    private func assertNarrow(_ window: XCUIElement) {
        XCTAssertEqual(window.frame.width, 690, accuracy: 2)
        XCTAssertEqual(window.frame.height, 500, accuracy: 2)
    }

    @MainActor
    private func assertUsableGrid(_ grid: XCUIElement, context: String) {
        XCTAssertGreaterThanOrEqual(
            grid.frame.width,
            495,
            "The thumbnail content must retain its 500pt minimum width with \(context)"
        )
        XCTAssertGreaterThanOrEqual(
            grid.frame.height,
            335,
            "The thumbnail content must retain its 340pt minimum height with \(context)"
        )
        let photoCell = firstPhotoCell()
        XCTAssertTrue(photoCell.waitForExistence(timeout: 3))
        XCTAssertTrue(grid.frame.intersects(photoCell.frame), "At least one thumbnail must remain visible with \(context)")
    }
}
