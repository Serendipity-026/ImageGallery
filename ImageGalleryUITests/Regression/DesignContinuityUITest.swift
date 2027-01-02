import XCTest

class DesignContinuityCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func check(_ mode: String) throws {
        let window = app.windows["ImageGallery.MainWindow"]
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let id = cell.identifier
        func visibleItem(_ node: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if node.identifier == id && !node.frame.isEmpty { return node }
            for child in node.children {
                if let item = visibleItem(child) { return item }
            }
            return nil
        }
        let original = try XCTUnwrap(visibleItem(window.snapshot())).frame
        let filter = app.buttons["libraryToolbarFilter"]
        let start = filter.frame
        for i in 0..<3 {
            filter.hover()
            if i == 0 { captureDesignWindow("hover-" + mode) }
            cell.hover()
            if i == 2 { captureDesignWindow("hover-end-" + mode) }
        }
        XCTAssertEqual(filter.frame, start)
        XCTAssertEqual(try XCTUnwrap(visibleItem(window.snapshot())).frame, original)
        cell.click()
        XCTAssertTrue(cell.isSelected)
        func capture(_ state: String) throws {
            let snap = try window.snapshot()
            func flatten(_ item: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
                [item] + item.children.flatMap(flatten)
            }
            let nodes = flatten(snap).filter { !$0.frame.isEmpty && snap.frame.contains($0.frame) }
            let photos = Set(nodes.filter { $0.identifier.hasPrefix("photoCell-") }.map(\.identifier))
            let rows = Set(nodes.filter { $0.identifier.hasPrefix("sidebar-") && !$0.identifier.contains("add-") }.map(\.identifier))
            let attributes = ["类型", TestCopy.string("inspectorLabelDimensions"), TestCopy.string("inspectorLabelFileSize"), TestCopy.string("inspectorAspectRatio"), TestCopy.string("inspectorMaterialDate"), TestCopy.string("inspectorLabelPath"), TestCopy.string("inspectorLabelFolder")].filter { name in
                nodes.contains { $0.label == name || $0.label.hasPrefix(name + ",") || ($0.value as? String) == name }
            }
            print("DS08|\(mode)|\(state)|\(snap.frame.width)|\(photos.count)|\(rows.count)|\(attributes.count)")
            captureDesignWindow("density-\(mode)-\(state)")
        }
        try capture("grid")
        cell.doubleClick()
        let details = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.click()
        XCTAssertTrue(app.buttons["photoInfoRating-3"].waitForExistence(timeout: 4))
        try capture("inspector")
        app.typeKey(.escape, modifierFlags: [])
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["nativePhotoGrid"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["sidebar-allPhotos"].waitForExistence(timeout: 4))
        let returned = try XCTUnwrap(visibleItem(window.snapshot()))
        print("DS08 return \(original) -> \(returned.frame)")
        XCTAssertEqual(returned.frame.minX, original.minX, accuracy: 1)
        XCTAssertEqual(returned.frame.minY, original.minY, accuracy: 1)
        XCTAssertEqual(returned.frame.width, original.width, accuracy: 1)
        captureDesignWindow("returned-" + mode)
        XCTAssertTrue(returned.isSelected)
    }
}

final class WideContinuityUITest: DesignContinuityCase, @unchecked Sendable {
    @MainActor
    func test_grid() throws { try check("wide") }
}

final class NarrowContinuityUITest: DesignContinuityCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1"] }
    @MainActor
    func test_grid() throws { try check("narrow") }
}

final class ToolbarFeedbackUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_sortMenuEscapePreservesChoiceBeforeAndAfterChange() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let sort = app.descendants(matching: .any)["libraryToolbarSort"]
        XCTAssertTrue(sort.waitForExistence(timeout: 5))
        let original = sort.value as? String
        XCTAssertEqual(original, TestCopy.string("sortFilenameAsc"))
        let option = app.menuItems[TestCopy.string("sortFilenameDesc")]
        sort.click()
        XCTAssertTrue(option.waitForExistence(timeout: 3))
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(option.waitForNonExistence(timeout: 3))
        XCTAssertEqual(sort.value as? String, original)
        sort.click()
        option.click()
        XCTAssertEqual(sort.value as? String, TestCopy.string("sortFilenameDesc"))
        sort.click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertEqual(sort.value as? String, TestCopy.string("sortFilenameDesc"))
        captureDesignWindow("feedback-sort")
    }

    @MainActor
    func test_dragOutsideCancelsPressAndNextClickStillOpensFilter() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let filter = app.buttons["libraryToolbarFilter"]
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(filter.waitForExistence(timeout: 4))
        let frame = filter.frame
        let middle = CGVector(dx: 0.5, dy: 0.5)
        for _ in 0..<3 {
            filter.hover()
            cell.hover()
        }
        filter.hover()
        captureDesignWindow("feedback-hover")
        filter.coordinate(withNormalizedOffset: middle).click(
            forDuration: 0.15, thenDragTo: cell.coordinate(withNormalizedOffset: middle)
        )
        XCTAssertFalse(panel.exists)
        XCTAssertFalse(filter.isSelected)
        XCTAssertEqual(filter.frame, frame)
        captureDesignWindow("feedback-cancel")
        // Press inside the button padding, outside its 16 pt glyph.
        filter.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.5)).click()
        XCTAssertTrue(panel.waitForExistence(timeout: 4))
        XCTAssertTrue(filter.isSelected)
        cell.hover()
        captureDesignWindow("feedback-active")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
        XCTAssertFalse(filter.isSelected)
        XCTAssertEqual(filter.frame, frame)
        captureDesignWindow("feedback-end")
    }
}
