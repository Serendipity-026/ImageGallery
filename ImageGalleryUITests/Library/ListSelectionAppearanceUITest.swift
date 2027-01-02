import XCTest

/// Keep short and scrolling tables comparable without altering user preferences.
class ListSelectionAppearanceCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (makeFallbackFixturePNG(scale: 0.25), "png") }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "light"] }

    @MainActor
    func inspectList(named name: String, fastScroll: Bool = false) {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        let zoom = app.sliders["libraryThumbnailZoomSlider"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 4))
        let originalSize = zoom.value as? String
        let mode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        mode.click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let first = table.descendants(matching: .outlineRow).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertTrue(zoom.waitForNonExistence(timeout: 4))
        XCTAssertFalse(app.buttons["libraryToolbarZoomIn"].exists)
        XCTAssertFalse(app.buttons["libraryToolbarZoomOut"].exists)
        // The outline's AX frame includes the sidebar. Anchor inside a
        // visible data cell so the click cannot switch the library scope.
        let sizes = table.staticTexts.matching(identifier: "listFileSize")
        let size = sizes.firstMatch
        XCTAssertTrue(size.waitForExistence(timeout: 4))
        let pitch = sizes.element(boundBy: 1).frame.midY - size.frame.midY
        XCTAssertEqual(pitch, 48, accuracy: 1)
        size.click()
        captureDesignWindow(name)
        app.typeKey("a", modifierFlags: .command)
        let info = app.buttons["libraryToolbarSelectionInfo"]
        XCTAssertFalse(info.isSelected)
        info.click()
        let count = type(of: self).uiTestImportFixtureCount
        XCTAssertTrue(app.staticTexts[TestCopy.format("inspectorSelectedMaterials", count)].waitForExistence(timeout: 5))
        XCTAssertTrue(info.isSelected)
        captureDesignWindow(name + "-selection")
        let last = sizes.element(boundBy: count - 1)
        var bottomY: CGFloat?
        if count > 30 {
            let window = app.windows["ImageGallery.MainWindow"]
            let target = window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
            // Exercise a large jump and a stepped scroll on the same fixture.
            if fastScroll {
                target.scroll(byDeltaX: 0, deltaY: 5000)
            } else {
                for _ in 0..<8 {
                    target.scroll(byDeltaX: 0, deltaY: 450)
                    if last.isHittable { break }
                }
            }
            XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 4))
            captureDesignWindow(name + "-scrolled")
            bottomY = last.frame.midY
        }
        app.buttons["batchPhotoInfoInspectorClose"].click()
        XCTAssertTrue(app.buttons["batchPhotoInfoInspectorClose"].waitForNonExistence(timeout: 4))
        XCTAssertFalse(info.isSelected)
        // Resizing the table can remount rows. Hit a visible file-size
        // element in the current viewport instead of reusing its old frame.
        if let bottomY {
            captureDesignWindow(name + "-closed")
            func verifyBottom(_ stage: String) {
                XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 4))
                let y = last.frame.midY
                print("List rhythm", name, stage, bottomY, y)
                XCTAssertEqual(y, bottomY, accuracy: 1)
            }
            verifyBottom("closed")
            app.buttons["libraryToolbarSelectionInfo"].click()
            let close = app.buttons["batchPhotoInfoInspectorClose"]
            XCTAssertTrue(close.waitForExistence(timeout: 4))
            verifyBottom("reopened")
            close.click()
            XCTAssertTrue(close.waitForNonExistence(timeout: 4))
            verifyBottom("closed again")
            sizes.element(boundBy: count - 6).click()
        } else {
            size.click()
        }
        captureDesignWindow(name + "-reselected")
        let selected = table.descendants(matching: .outlineRow).matching(NSPredicate(format: "selected == true"))
        XCTAssertEqual(selected.count, 1)
        if count == 3 {
            let third = table.staticTexts.matching(identifier: "listFileSize").element(boundBy: 2)
            XCUIElement.perform(withKeyModifiers: .command) { third.click() }
            XCTAssertEqual(selected.count, 2)
            size.click()
            XCTAssertEqual(selected.count, 1)
            XCUIElement.perform(withKeyModifiers: .shift) { third.click() }
            XCTAssertEqual(selected.count, 3)
        }
        mode.click()
        app.menuItems[TestCopy.string("layoutModeSquareFit")].click()
        XCTAssertTrue(zoom.waitForExistence(timeout: 4))
        XCTAssertEqual(zoom.value as? String, originalSize)
    }
}

final class ShortListSelectionUITest: ListSelectionAppearanceCase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    func testShortList() { inspectList(named: "short-list") }

    @MainActor
    func testSelectionSurvivesInactiveWindow() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let size = table.staticTexts["listFileSize"].firstMatch
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        size.click()
        app.typeKey("a", modifierFlags: .command)
        let selected = table.descendants(matching: .outlineRow).matching(NSPredicate(format: "selected == true"))
        XCTAssertEqual(selected.count, 3)
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows["ImageGallery.SettingsWindow"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        captureDesignWindow("inactive-list")
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(settings.waitForNonExistence(timeout: 4))
        XCTAssertEqual(selected.count, 3)
        captureDesignWindow("reactivated-list")
    }
}

final class LongListSelectionUITest: ListSelectionAppearanceCase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportFixtureCount: Int { 60 }
    @MainActor
    func testLongList() { inspectList(named: "long-list", fastScroll: true) }
}

final class DarkListSelectionUITest: ListSelectionAppearanceCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "dark"] }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 60 }
    @MainActor
    func testDarkList() { inspectList(named: "dark-list") }
}

final class NarrowListWorkspaceUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func testVisibleSidebarSelectionKeepsItsPosition() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        let images = app.buttons["sidebar-media-image"]
        XCTAssertTrue(images.waitForExistence(timeout: 4))
        let y = images.frame.midY
        images.click()
        XCTAssertTrue(images.wait(for: \.isSelected, toEqual: true, timeout: 4))
        captureDesignWindow("narrow-sidebar")
        XCTAssertEqual(images.frame.midY, y, accuracy: 1)
        XCTAssertTrue(app.buttons["sidebar-allPhotos"].isHittable)
    }

    @MainActor
    func testListKeepsSearchAvailable() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let size = app.outlines[TestCopy.string("a11yPhotoList")].staticTexts["listFileSize"].firstMatch
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        size.click()
        XCTAssertFalse(app.sliders["libraryThumbnailZoomSlider"].exists)
        captureDesignWindow("narrow-list")
        let date = app.outlines[TestCopy.string("a11yPhotoList")].staticTexts["listFileDate"].firstMatch
        XCTAssertTrue(date.exists)
        XCTAssertLessThanOrEqual(date.frame.maxX, app.windows["ImageGallery.MainWindow"].frame.maxX)
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(app.searchFields["libraryToolbarSearch"].waitForExistence(timeout: 4))
    }
}

final class ContrastListSelectionUITest: ListSelectionAppearanceCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-appearance", "light", "-uitest-increase-contrast", "YES"]
    }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    func testNativeSelection() { inspectList(named: "contrast-list") }
}
