import XCTest

final class LongTextUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestAutoOpensFixtureViewer: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-long-filename", "1", "-uitest-narrow-viewer", "1", "-uitest-appearance", "light"]
    }

    @MainActor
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
        XCTAssertFalse(path.exists)
        XCTAssertEqual(toggle.label, TestCopy.string("sidebarExpand"))
        let controlY = toggle.frame.midY
        XCTAssertLessThan(app.windows["ImageGallery.MainWindow"].frame.width, 850)
        XCTAssertTrue(panel.buttons["photoInfoPathCopy"].isHittable)
        captureDesignWindow("path-short")
        toggle.click()
        XCTAssertTrue(path.waitForExistence(timeout: 3))
        let full = path.value as? String ?? path.label
        XCTAssertTrue(full.hasSuffix(original))
        XCTAssertEqual(toggle.label, TestCopy.string("filterShowLess"))
        XCTAssertLessThanOrEqual(path.frame.maxX, panel.frame.maxX)
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.frame.midY, controlY, accuracy: 1)
        XCTAssertTrue(panel.buttons["photoInfoPathCopy"].isHittable)
        captureDesignWindow("path-expanded")
        toggle.click()
        XCTAssertTrue(path.waitForNonExistence(timeout: 3))
        XCTAssertEqual(toggle.frame.midY, controlY, accuracy: 1)
    }

    @MainActor
    func test_libraryLocationsExposeOnlyRealPaths() {
        XCTAssertTrue(app.buttons["viewerToolbarInspector"].waitForExistence(timeout: 8))
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        let library = settings.buttons[TestCopy.string("settingsCategoryLibrary")]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.click()
        XCTAssertTrue(settings.buttons["settingsDataPathCopy"].waitForExistence(timeout: 5))
        XCTAssertTrue(settings.staticTexts[TestCopy.string("settingsImportLocationEmpty")].exists)
        XCTAssertFalse(settings.buttons["settingsImportPathCopy"].exists)
        let item = XCTAttachment(screenshot: settings.screenshot())
        item.name = "settings-path"
        item.lifetime = .keepAlways
        add(item)
    }
}
