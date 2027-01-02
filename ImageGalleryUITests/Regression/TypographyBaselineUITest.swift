import XCTest

final class TypographyBaselineUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "light"] }

    @MainActor
    func test_simplifiedChineseRowsAndWrapping() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.click()
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        captureDesignWindow("filter-zh-Hans")
        assertRow(panel.staticTexts[TestCopy.string("inspectorLabelTags")], panel.staticTexts[TestCopy.string("emptyNoTags")])
        assertRow(panel.staticTexts[TestCopy.string("colorLabel")], panel.buttons["filterColor-none"])
        assertRow(panel.staticTexts[TestCopy.string("filterMinimumRating")], panel.buttons["filterRating-1"])
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5))

        app.typeKey("r", modifierFlags: [.command, .shift])
        let field = app.textFields["batchRenameTemplate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        captureDesignWindow("rename-zh-Hans")
        let hint = app.staticTexts["batchRenameHint"]
        XCTAssertTrue(hint.exists)
        XCTAssertLessThan(hint.frame.maxY, field.frame.minY)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        cell.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let detail = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        captureDesignWindow("detail-zh-Hans")
        assertRow(detail.staticTexts[TestCopy.string("inspectorLabelRating")], detail.buttons["photoInfoRating-1"])
        assertRow(detail.staticTexts[TestCopy.string("colorLabel")], detail.buttons["photoInfoColor-none"])
        assertRow(detail.staticTexts[TestCopy.string("inspectorLabelTags")], detail.staticTexts[TestCopy.string("emptyNoTags")])

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 5))
        let item = XCTAttachment(screenshot: settings.screenshot())
        item.name = "settings-zh-Hans"
        item.lifetime = .keepAlways
        add(item)
        let language = settings.staticTexts[TestCopy.string("settingsLanguageTitle")]
        let explanation = settings.staticTexts[TestCopy.string("settingsLanguageSubtitle")]
        XCTAssertTrue(explanation.exists)
        XCTAssertLessThan(language.frame.maxY, explanation.frame.minY)
        XCTAssertLessThan(explanation.frame.maxY, settings.staticTexts[TestCopy.string("settingsAppearanceLabel")].frame.minY)
        XCTAssertLessThanOrEqual(explanation.frame.height, language.frame.height + 1)
        assertRow(language, settings.descendants(matching: .any)["settingsLanguagePicker"])
        assertRow(settings.staticTexts[TestCopy.string("settingsAppearanceLabel")], settings.descendants(matching: .any)["settingsAppearancePicker"])
        assertRow(settings.staticTexts[TestCopy.string("settingsResetAllLabel")], settings.buttons["settingsResetAllButton"])
    }

    @MainActor
    private func assertRow(_ label: XCUIElement, _ value: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(label.exists, line: line)
        XCTAssertTrue(value.exists, line: line)
        let left = label.frame
        let right = value.frame
        print("DS-02.2", label.value as? String ?? label.label, left, right)
        XCTAssertLessThan(left.maxX, right.minX, line: line)
        XCTAssertEqual(left.midY, right.midY, accuracy: 1, line: line)
    }
}
