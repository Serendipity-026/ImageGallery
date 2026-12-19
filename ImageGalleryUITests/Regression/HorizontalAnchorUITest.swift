import XCTest

class HorizontalAnchorCase: BaseUITestCase {
    class var appearance: String { "light" }
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", appearance] }

    func checkAnchors() {
        let window = app.windows["ImageGallery.MainWindow"]
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let grid = app.scrollViews["nativePhotoGrid"]
        let sidebar = window.descendants(matching: .any)["sidebar-allPhotos"]
        let first = cell.frame
        let start = grid.frame
        let row = sidebar.frame
        XCTAssertEqual(row.minX - window.frame.minX, 8, accuracy: 1)
        XCTAssertEqual(start.minX - row.maxX, 8, accuracy: 1)
        XCTAssertEqual(first.minX - start.minX, 20, accuracy: 1)
        captureDesignWindow("anchor-grid-" + type(of: self).appearance)

        app.typeKey("a", modifierFlags: .command)
        let info = app.buttons["libraryToolbarSelectionInfo"]
        XCTAssertTrue(info.waitForExistence(timeout: 4))
        let toolbarX = info.frame.midX
        info.click()
        let panel = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        let heading = panel.staticTexts["批量信息"]
        XCTAssertTrue(heading.exists)
        captureDesignWindow("anchor-panel-" + type(of: self).appearance)
        XCTAssertEqual(grid.frame.maxX, panel.frame.minX, accuracy: 1)
        XCTAssertEqual(panel.frame.maxX, window.frame.maxX, accuracy: 1)
        XCTAssertEqual(heading.frame.minX - panel.frame.minX, 16, accuracy: 1)
        for label in ["评分", "色标", "尺寸", "文件大小"] {
            XCTAssertEqual(panel.staticTexts[label].frame.minX, heading.frame.minX, accuracy: 1, label)
        }
        XCTAssertEqual(cell.frame.minX, first.minX, accuracy: 1)
        XCTAssertEqual(sidebar.frame.minX, row.minX, accuracy: 1)
        XCTAssertEqual(info.frame.midX, toolbarX, accuracy: 1)
        print("DS-03.1", window.frame, start, first, panel.frame, heading.frame, toolbarX)
    }
}

final class HorizontalAnchorUITest: HorizontalAnchorCase {
    func test_libraryAndInspectorAnchors() { checkAnchors() }
}

final class DarkHorizontalAnchorUITest: HorizontalAnchorCase {
    override class var appearance: String { "dark" }
    func test_libraryAndInspectorAnchors() { checkAnchors() }
}
