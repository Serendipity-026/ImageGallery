import XCTest

/// Sample real accessibility names and bounds separately from symbol point sizes.
class SymbolInventoryCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    class var appearance: String { "light" }

    @MainActor
    func inspectSymbols() throws {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.click()
        try inspect("library", [
            "libraryToolbarSearchButton", "libraryToolbarFilter", "importMessagesButton",
            "libraryToolbarSelectionInfo", "libraryToolbarZoomOut", "libraryToolbarZoomIn",
            "libraryToolbarImport", "libraryToolbarExport", "libraryToolbarDelete"
        ])
        // Sample the pair again after actual interaction to distinguish label drift
        // from a broken zoom action. Return to the original preset before viewing.
        let slider = app.sliders["libraryThumbnailZoomSlider"]
        let initial = try XCTUnwrap(slider.value as? NSNumber)
        app.buttons["libraryToolbarZoomIn"].click()
        let larger = try XCTUnwrap(slider.value as? NSNumber)
        XCTAssertGreaterThan(larger.doubleValue, initial.doubleValue)
        try inspect("zoom", ["libraryToolbarZoomOut", "libraryToolbarZoomIn"])
        app.buttons["libraryToolbarZoomOut"].click()
        XCTAssertEqual(slider.value as? NSNumber, initial)
        let smaller = app.buttons["libraryToolbarZoomOut"]
        let largerButton = app.buttons["libraryToolbarZoomIn"]
        for _ in 0..<6 where smaller.isEnabled { smaller.click() }
        XCTAssertFalse(smaller.isEnabled)
        try inspect("minimum", ["libraryToolbarZoomOut", "libraryToolbarZoomIn"])
        for _ in 0..<6 where largerButton.isEnabled { largerButton.click() }
        XCTAssertFalse(largerButton.isEnabled)
        try inspect("maximum", ["libraryToolbarZoomOut", "libraryToolbarZoomIn"])
        for _ in 0..<6 where (slider.value as? NSNumber)?.doubleValue ?? 0 > initial.doubleValue {
            smaller.click()
        }
        XCTAssertEqual(slider.value as? NSNumber, initial)
        photo.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        try inspect("viewer", [
            "viewerToolbarBack", "viewerToolbarZoomOut", "viewerToolbarZoomIn",
            "viewerToolbarShare", "viewerToolbarInspector", "viewerToolbarMore"
        ])
        let inspector = app.buttons["viewerToolbarInspector"]
        inspector.click()
        XCTAssertTrue(inspector.isSelected)
        try inspect("details", ["viewerToolbarInspector"])
        inspector.click()
        XCTAssertFalse(inspector.isSelected)
    }

    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", appearance] }

    @MainActor
    private func inspect(_ scene: String, _ ids: [String]) throws {
        let window = app.windows["ImageGallery.MainWindow"]
        // Read one consistent accessibility tree, including native menu titles.
        let snapshot = try window.snapshot()
        func collect(_ node: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
            [node] + node.children.flatMap { collect($0) }
        }
        let tree = collect(snapshot)
        for id in ids {
            let matches = tree.filter { $0.identifier == id }
            let control = try XCTUnwrap(matches.first, id)
            let frame = control.frame
            let y = frame.midY - snapshot.frame.minY
            let fields = [type(of: self).appearance, scene, id, control.label, control.title,
                          String(Double(frame.width)), String(Double(frame.height)), String(Double(y)),
                          String(control.isEnabled)]
            print("DS05|" + fields.joined(separator: "|"))
            XCTAssertEqual(matches.count, 1, id)
            if id == "libraryToolbarZoomIn" { XCTAssertEqual(control.label, TestCopy.string("a11yToolbarZoomIn")) }
            if id == "libraryToolbarZoomOut" { XCTAssertEqual(control.label, TestCopy.string("a11yToolbarZoomOut")) }
            XCTAssertEqual(y, 26, accuracy: 1, id)
            if control.elementType == .menuButton {
                // This is the menu's AX child, distinct from the toolbar's outer slot.
                XCTAssertFalse(control.title.isEmpty && control.label.isEmpty, id)
                XCTAssertTrue(window.menuButtons[id].isHittable)
            } else {
                XCTAssertFalse(control.label.isEmpty, id)
                XCTAssertGreaterThanOrEqual(frame.width, 24, id)
                XCTAssertGreaterThanOrEqual(frame.height, 24, id)
            }
        }
        captureDesignWindow("symbols-" + scene + "-" + type(of: self).appearance)
    }
}

final class SymbolInventoryUITest: SymbolInventoryCase, @unchecked Sendable {
    @MainActor
    func test_toolbarSymbols() throws { try inspectSymbols() }
}

final class DarkSymbolInventoryUITest: SymbolInventoryCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    func test_toolbarSymbols() throws { try inspectSymbols() }
}
