import XCTest

final class LongTextUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestAutoOpensFixtureViewer: Bool { true }
    override class var additionalLaunchArguments: [String] {
        ["-uitest-long-filename", "1", "-uitest-narrow-viewer", "1", "-uitest-appearance", "light"]
    }

    func test_narrowInspectorExpandsAndCollapsesTheOriginalPath() {
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 8))
        info.click()
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        let toggle = panel.buttons["photoInfoPathToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        let name = panel.buttons["photoInfoRename"]
        let path = panel.staticTexts["photoInfoPath"]
        let original = name.label
        XCTAssertTrue(original.hasSuffix("import-fixture.png"))
        XCTAssertGreaterThan(original.count, 70)
        let full = path.value as? String ?? path.label
        XCTAssertTrue(full.hasSuffix(original))
        let collapsed = path.frame
        let controlY = toggle.frame.midY
        XCTAssertLessThan(app.windows["ImageGallery.MainWindow"].frame.width, 850)
        XCTAssertTrue(panel.buttons["photoInfoPathCopy"].isHittable)
        captureDesignWindow("path-short")
        toggle.click()
        XCTAssertGreaterThan(path.frame.height, collapsed.height)
        XCTAssertLessThanOrEqual(path.frame.maxX, panel.frame.maxX)
        XCTAssertEqual(path.value as? String ?? path.label, full)
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.frame.midY, controlY, accuracy: 1)
        XCTAssertTrue(panel.buttons["photoInfoPathCopy"].isHittable)
        captureDesignWindow("path-expanded")
        toggle.click()
        XCTAssertEqual(path.frame.height, collapsed.height, accuracy: 1)
    }

    func test_libraryLocationsExposeOnlyRealPaths() {
        XCTAssertTrue(app.buttons["viewerToolbarInspector"].waitForExistence(timeout: 8))
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        let library = settings.buttons["图库"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.click()
        XCTAssertTrue(settings.buttons["settingsDataPathCopy"].waitForExistence(timeout: 5))
        XCTAssertTrue(settings.staticTexts["未设置"].exists)
        XCTAssertFalse(settings.buttons["settingsImportPathCopy"].exists)
        let item = XCTAttachment(screenshot: settings.screenshot())
        item.name = "settings-path"
        item.lifetime = .keepAlways
        add(item)
    }
}
