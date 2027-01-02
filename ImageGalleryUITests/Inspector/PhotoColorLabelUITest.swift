import XCTest

class PhotoColorLabelCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func colorMenuItem(_ name: String) -> XCUIElement {
        // AppKit prefixes an attributed title with a swatch. Match the whole
        // color name so that red cannot also match pink.
        app.menuItems.matching(NSPredicate(
            format: "(identifier == %@ OR identifier == 'selectColor:') AND (title == %@ OR title ENDSWITH %@)",
            "selectColorLabel:", name, " " + name
        )).firstMatch
    }

    @MainActor
    func checkMixedSelection(appearance: String) {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let items = (1...3).map { cells.matching(NSPredicate(format: "label == %@", "import-fixture-\($0).png")).firstMatch }
        for item in items { XCTAssertTrue(item.waitForExistence(timeout: 10)) }
        let ids = items.map { String($0.identifier.dropFirst("photoCell-".count)) }
        func star(_ index: Int, _ value: Int) -> XCUIElement { app.buttons["photoRating-\(ids[index])-\(value)"] }
        func setColor(_ index: Int, _ label: String) {
            app.buttons["photoColorLabel-\(ids[index])"].click()
            colorMenuItem(label).click()
        }
        func colors() -> [String] {
            ids.map { app.buttons["photoColorLabel-\($0)"].value as? String ?? "?" }
        }
        star(0, 3).click()
        setColor(0, TestCopy.string("colorLabelRed"))
        star(1, 2).click()
        setColor(1, TestCopy.string("colorLabelBlue"))
        XCUIElement.perform(withKeyModifiers: [.command]) { items[0].click() }
        XCTAssertTrue(items[0].isSelected && items[1].isSelected && !items[2].isSelected)
        XCTAssertEqual(star(0, 3).label, TestCopy.format("setSelectionRating", 2, 3))
        setColor(0, TestCopy.string("colorLabelRed"))
        XCTAssertEqual(colors(), [TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelNone")])
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(colors(), [TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelBlue"), TestCopy.string("colorLabelNone")])
        star(0, 3).click()
        XCTAssertEqual(star(0, 3).label, TestCopy.format("clearSelectionRating", 2))
        XCTAssertEqual(star(1, 3).value as? String, TestCopy.string("photoRatingSelected"))
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(star(1, 3).value as? String, TestCopy.string("photoRatingUnselected"))
        app.buttons["libraryToolbarSelectionInfo"].click()
        let groupStar = app.buttons["batchPhotoInfoRating-3"]
        XCTAssertTrue(groupStar.waitForExistence(timeout: 5))
        groupStar.click()
        XCTAssertEqual(star(1, 3).value as? String, TestCopy.string("photoRatingSelected"))
        app.typeKey("z", modifierFlags: .command)
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let stars = ids.map { app.buttons["listPhotoRating-\($0)-3"] }
        XCTAssertTrue(stars[0].waitForExistence(timeout: 5))
        XCTAssertEqual(stars.map(\.isSelected), [true, false, false])
        captureDesignWindow("list-" + appearance + "-mixed")
        stars[0].click()
        XCTAssertEqual(stars.map(\.isSelected), [true, true, false])
        let chips = ids.map { app.buttons["listPhotoColorLabel-\($0)"] }
        chips[0].click()
        colorMenuItem(TestCopy.string("colorLabelRed")).click()
        XCTAssertEqual(chips.map { $0.value as? String }, [TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelNone")])
        captureDesignWindow("list-" + appearance + "-applied")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(chips.map { $0.value as? String }, [TestCopy.string("colorLabelRed"), TestCopy.string("colorLabelBlue"), TestCopy.string("colorLabelNone")])
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(stars.map(\.isSelected), [true, false, false])
        XCTAssertTrue(groupStar.exists)
        captureDesignWindow("list-" + appearance + "-restored")
        stars[0].click()
        XCTAssertEqual(stars.map(\.isSelected), [true, true, false])
        stars[0].click()
        XCTAssertEqual(stars.map(\.isSelected), [false, false, false])
    }
}

final class DarkMixedSelectionUITest: PhotoColorLabelCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "dark"] }

    @MainActor
    func testMixedSelectionUndo() {
        checkMixedSelection(appearance: "dark")
    }
}

final class PhotoColorLabelUITest: PhotoColorLabelCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "light"] }

    @MainActor
    func testViewerRatingAndColorRoundTripToGrid() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let id = String(cell.identifier.dropFirst("photoCell-".count))
        cell.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let star = app.buttons["photoInfoRating-3"]
        let blue = app.buttons["photoInfoColor-blue"]
        let none = app.buttons["photoInfoColor-none"]
        XCTAssertTrue(star.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(star.frame.width, 24)
        XCTAssertGreaterThanOrEqual(blue.frame.width, 24)
        XCTAssertFalse(star.isSelected)
        XCTAssertTrue(none.isSelected)
        app.typeKey("3", modifierFlags: .command)
        XCTAssertTrue(star.isSelected)
        let imageMenu = app.menuBars.menuBarItems[TestCopy.string("menuImage")]
        imageMenu.click()
        let ratingMenu = imageMenu.menuItems[TestCopy.string("inspectorLabelRating")]
        ratingMenu.hover()
        let clear = ratingMenu.menuItems[TestCopy.string("toolbarRatingClear")]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        XCTAssertEqual(imageMenu.menuItems.matching(identifier: TestCopy.string("toolbarRatingClear")).count, 1)
        clear.click()
        XCTAssertFalse(star.isSelected)
        app.typeKey("3", modifierFlags: .command)
        XCTAssertTrue(star.isSelected)
        app.typeKey("0", modifierFlags: .command)
        XCTAssertFalse(star.isSelected)
        captureDesignWindow("asset-inspector-before")
        let bounds = blue.frame
        star.click()
        XCTAssertTrue(star.isSelected)
        star.click()
        XCTAssertFalse(star.isSelected)
        star.click()
        blue.click()
        XCTAssertTrue(blue.isSelected)
        XCTAssertEqual(blue.frame, bounds)
        blue.click()
        XCTAssertTrue(none.isSelected)
        blue.click()
        XCTAssertTrue(star.isSelected && blue.isSelected)
        captureDesignWindow("asset-inspector")
        app.buttons["viewerToolbarBack"].click()
        let gridStar = app.buttons["photoRating-\(id)-3"]
        XCTAssertTrue(gridStar.waitForExistence(timeout: 5))
        XCTAssertEqual(gridStar.value as? String, TestCopy.string("photoRatingSelected"))
        XCTAssertEqual(app.buttons["photoColorLabel-\(id)"].value as? String, TestCopy.string("colorLabelBlue"))
        captureDesignWindow("asset-grid")
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let listStar = app.buttons["listPhotoRating-\(id)-3"]
        XCTAssertTrue(listStar.waitForExistence(timeout: 5))
        XCTAssertTrue(listStar.isSelected)
        XCTAssertEqual(app.buttons["listPhotoColorLabel-\(id)"].value as? String, TestCopy.string("colorLabelBlue"))
        captureDesignWindow("asset-list")
        listStar.click()
        XCTAssertFalse(listStar.isSelected)
    }

    @MainActor
    func testColorLabelCanBeSetAndCleared() {
        let button = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'photoColorLabel-'")).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.click()
        let red = colorMenuItem(TestCopy.string("colorLabelRed"))
        XCTAssertTrue(red.waitForExistence(timeout: 3))
        XCTAssertTrue(colorMenuItem(TestCopy.string("colorLabelOrange")).exists)
        XCTAssertTrue(colorMenuItem(TestCopy.string("colorLabelPink")).exists)
        red.click()
        XCTAssertEqual(button.value as? String, TestCopy.string("colorLabelRed"))
        button.click()
        XCTAssertTrue(red.waitForExistence(timeout: 3))
        red.click()
        XCTAssertEqual(button.value as? String, TestCopy.string("colorLabelNone"))
    }

    @MainActor
    func testRatingAndColorRespectMultiSelectionAndClear() {
        let cells = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let first = cells.matching(NSPredicate(format: "label == 'import-fixture-1.png'")).firstMatch
        let second = cells.matching(NSPredicate(format: "label == 'import-fixture-2.png'")).firstMatch
        let third = cells.matching(NSPredicate(format: "label == 'import-fixture-3.png'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertTrue(third.waitForExistence(timeout: 5))
        let ids = [first, second, third].map { String($0.identifier.dropFirst("photoCell-".count)) }
        func star(_ index: Int, _ value: Int) -> XCUIElement { app.buttons["photoRating-\(ids[index])-\(value)"] }
        func color(_ index: Int) -> XCUIElement { app.buttons["photoColorLabel-\(ids[index])"] }

        first.click()
        XCUIElement.perform(withKeyModifiers: [.command]) { second.click() }
        star(0, 3).click()
        XCTAssertEqual(star(0, 3).value as? String, TestCopy.string("photoRatingSelected"))
        XCTAssertEqual(star(0, 3).label, TestCopy.format("clearSelectionRating", 2))
        XCTAssertEqual(star(0, 2).label, TestCopy.format("setSelectionRating", 2, 2))
        XCTAssertEqual(star(1, 3).value as? String, TestCopy.string("photoRatingSelected"))
        star(0, 2).click()
        XCTAssertEqual(star(1, 3).value as? String, TestCopy.string("photoRatingUnselected"))
        star(0, 2).click()
        XCTAssertEqual(star(1, 1).value as? String, TestCopy.string("photoRatingUnselected"))

        color(0).click()
        colorMenuItem(TestCopy.string("colorLabelRed")).click()
        XCTAssertEqual(color(0).value as? String, TestCopy.string("colorLabelRed"))
        XCTAssertEqual(color(1).value as? String, TestCopy.string("colorLabelRed"))
        color(0).click()
        colorMenuItem(TestCopy.string("colorLabelBlue")).click()
        XCTAssertEqual(color(1).value as? String, TestCopy.string("colorLabelBlue"))
        color(0).click()
        colorMenuItem(TestCopy.string("colorLabelBlue")).click()
        XCTAssertEqual(color(1).value as? String, TestCopy.string("colorLabelNone"))

        star(2, 2).click()
        XCTAssertTrue(third.isSelected)
        XCTAssertFalse(first.isSelected)
        XCTAssertEqual(star(2, 2).value as? String, TestCopy.string("photoRatingSelected"))
        XCTAssertEqual(star(0, 1).value as? String, TestCopy.string("photoRatingUnselected"))
        star(2, 3).click()
        XCTAssertEqual(star(2, 3).value as? String, TestCopy.string("photoRatingSelected"))
        star(2, 3).click()
        XCTAssertEqual(star(2, 1).value as? String, TestCopy.string("photoRatingUnselected"))
        color(0).click()
        colorMenuItem(TestCopy.string("colorLabelGreen")).click()
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(third.isSelected)
        XCTAssertEqual(color(0).value as? String, TestCopy.string("colorLabelGreen"))
        XCTAssertEqual(color(2).value as? String, TestCopy.string("colorLabelNone"))
    }

    @MainActor
    func testMixedSelectionUsesCommonValueAndPreservesUnselectedItem() {
        checkMixedSelection(appearance: "light")
    }

    @MainActor
    func testFilenameAppearsBelowThePhotoWhenEnabled() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        app.menuItems[TestSystemCopy.settingsMenuItem.text].click()
        let settings = app.windows["ImageGallery.SettingsWindow"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.buttons[TestCopy.string("settingsCategoryViewing")].click()
        let toggle = settings.descendants(matching: .any)["settingsShowFilenameToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        if (toggle.value as? String) != "1" { toggle.click() }
        settings.buttons[XCUIIdentifierCloseWindow].click()
        let filename = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'photoFilename-'")).firstMatch
        XCTAssertTrue(filename.waitForExistence(timeout: 5))
        let color = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'photoColorLabel-'")).firstMatch
        XCTAssertTrue(color.waitForExistence(timeout: 5))
        // AppKit reports text and button accessibility frames with slightly
        // different Retina rounding from their underlying layout frames.
        XCTAssertGreaterThanOrEqual(filename.frame.minY, color.frame.maxY - 4)
        let filenames = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'photoFilename-'"))
        XCTAssertGreaterThanOrEqual(filenames.count, 3)
        let firstY = filenames.element(boundBy: 0).frame.minY
        for index in 1..<3 {
            XCTAssertEqual(filenames.element(boundBy: index).frame.minY, firstY, accuracy: 2)
        }
    }
}
