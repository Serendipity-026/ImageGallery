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
        setColor(0, "红色")
        star(1, 2).click()
        setColor(1, "蓝色")
        XCUIElement.perform(withKeyModifiers: [.command]) { items[0].click() }
        XCTAssertTrue(items[0].isSelected && items[1].isSelected && !items[2].isSelected)
        XCTAssertEqual(star(0, 3).label, "将 2 项素材设为 3 星")
        setColor(0, "红色")
        XCTAssertEqual(colors(), ["红色", "红色", "无色标"])
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(colors(), ["红色", "蓝色", "无色标"])
        star(0, 3).click()
        XCTAssertEqual(star(0, 3).label, "清除 2 项素材的评分")
        XCTAssertEqual(star(1, 3).value as? String, "已评到此星级")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(star(1, 3).value as? String, "未评到此星级")
        app.buttons["libraryToolbarSelectionInfo"].click()
        let groupStar = app.buttons["batchPhotoInfoRating-3"]
        XCTAssertTrue(groupStar.waitForExistence(timeout: 5))
        groupStar.click()
        XCTAssertEqual(star(1, 3).value as? String, "已评到此星级")
        app.typeKey("z", modifierFlags: .command)
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems["列表"].click()
        let stars = ids.map { app.buttons["listPhotoRating-\($0)-3"] }
        XCTAssertTrue(stars[0].waitForExistence(timeout: 5))
        XCTAssertEqual(stars.map(\.isSelected), [true, false, false])
        captureDesignWindow("list-" + appearance + "-mixed")
        stars[0].click()
        XCTAssertEqual(stars.map(\.isSelected), [true, true, false])
        let chips = ids.map { app.buttons["listPhotoColorLabel-\($0)"] }
        chips[0].click()
        colorMenuItem("红色").click()
        XCTAssertEqual(chips.map { $0.value as? String }, ["红色", "红色", "无色标"])
        captureDesignWindow("list-" + appearance + "-applied")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(chips.map { $0.value as? String }, ["红色", "蓝色", "无色标"])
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
        let imageMenu = app.menuBars.menuBarItems["图像"]
        imageMenu.click()
        let ratingMenu = imageMenu.menuItems["评分"]
        ratingMenu.hover()
        let clear = ratingMenu.menuItems["清除评分"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        XCTAssertEqual(imageMenu.menuItems.matching(identifier: "清除评分").count, 1)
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
        XCTAssertEqual(gridStar.value as? String, "已评到此星级")
        XCTAssertEqual(app.buttons["photoColorLabel-\(id)"].value as? String, "蓝色")
        captureDesignWindow("asset-grid")
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems["列表"].click()
        let listStar = app.buttons["listPhotoRating-\(id)-3"]
        XCTAssertTrue(listStar.waitForExistence(timeout: 5))
        XCTAssertTrue(listStar.isSelected)
        XCTAssertEqual(app.buttons["listPhotoColorLabel-\(id)"].value as? String, "蓝色")
        captureDesignWindow("asset-list")
        listStar.click()
        XCTAssertFalse(listStar.isSelected)
    }

    @MainActor
    func testColorLabelCanBeSetAndCleared() {
        let button = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'photoColorLabel-'")).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.click()
        let red = colorMenuItem("红色")
        XCTAssertTrue(red.waitForExistence(timeout: 3))
        XCTAssertTrue(colorMenuItem("橙色").exists)
        XCTAssertTrue(colorMenuItem("粉红色").exists)
        red.click()
        XCTAssertEqual(button.value as? String, "红色")
        button.click()
        XCTAssertTrue(red.waitForExistence(timeout: 3))
        red.click()
        XCTAssertEqual(button.value as? String, "无色标")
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
        XCTAssertEqual(star(0, 3).value as? String, "已评到此星级")
        XCTAssertEqual(star(0, 3).label, "清除 2 项素材的评分")
        XCTAssertEqual(star(0, 2).label, "将 2 项素材设为 2 星")
        XCTAssertEqual(star(1, 3).value as? String, "已评到此星级")
        star(0, 2).click()
        XCTAssertEqual(star(1, 3).value as? String, "未评到此星级")
        star(0, 2).click()
        XCTAssertEqual(star(1, 1).value as? String, "未评到此星级")

        color(0).click()
        colorMenuItem("红色").click()
        XCTAssertEqual(color(0).value as? String, "红色")
        XCTAssertEqual(color(1).value as? String, "红色")
        color(0).click()
        colorMenuItem("蓝色").click()
        XCTAssertEqual(color(1).value as? String, "蓝色")
        color(0).click()
        colorMenuItem("蓝色").click()
        XCTAssertEqual(color(1).value as? String, "无色标")

        star(2, 2).click()
        XCTAssertTrue(third.isSelected)
        XCTAssertFalse(first.isSelected)
        XCTAssertEqual(star(2, 2).value as? String, "已评到此星级")
        XCTAssertEqual(star(0, 1).value as? String, "未评到此星级")
        star(2, 3).click()
        XCTAssertEqual(star(2, 3).value as? String, "已评到此星级")
        star(2, 3).click()
        XCTAssertEqual(star(2, 1).value as? String, "未评到此星级")
        color(0).click()
        colorMenuItem("绿色").click()
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(third.isSelected)
        XCTAssertEqual(color(0).value as? String, "绿色")
        XCTAssertEqual(color(2).value as? String, "无色标")
    }

    @MainActor
    func testMixedSelectionUsesCommonValueAndPreservesUnselectedItem() {
        checkMixedSelection(appearance: "light")
    }

    @MainActor
    func testFilenameAppearsBelowThePhotoWhenEnabled() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        app.menuItems["设置…"].click()
        let settings = app.windows["ImageGallery.SettingsWindow"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.buttons["查看"].click()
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
