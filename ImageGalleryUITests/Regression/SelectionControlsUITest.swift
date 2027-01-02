import XCTest

final class SelectionControlsUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_settingsChoiceKeyboardAndSwitch() {
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows["ImageGallery.SettingsWindow"]
        let group = settings.descendants(matching: .any)["settingsAppearancePicker"]
        XCTAssertTrue(group.waitForExistence(timeout: 5))
        let light = group.buttons[TestCopy.string("appearanceModeLight")]
        let dark = group.buttons[TestCopy.string("appearanceModeDark")]
        light.click()
        XCTAssertTrue(light.isSelected)
        let initial = group.frame
        capture(settings, "pointer")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(dark.isSelected)
        XCTAssertFalse(light.isSelected)
        XCTAssertEqual(group.frame, initial)
        capture(settings, "keyboard")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(light.isSelected)
        settings.buttons[TestCopy.string("settingsCategoryViewing")].click()
        let toggle = settings.descendants(matching: .any)["settingsShowFilenameToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        let value = toggle.value as? NSNumber
        XCTAssertNotNil(value)
        let frame = toggle.frame
        capture(settings, "switch-before")
        toggle.click()
        XCTAssertNotEqual(toggle.value as? NSNumber, value)
        XCTAssertEqual(toggle.frame, frame)
        capture(settings, "switch")
        toggle.click()
        XCTAssertEqual(toggle.value as? NSNumber, value)
    }

    @MainActor
    func test_dateCheckboxesAreIndependent() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let more = panel.buttons["filterMoreOptions"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        XCTAssertFalse(more.isSelected)
        more.click()
        XCTAssertTrue(more.wait(for: \.isSelected, toEqual: true, timeout: 3))
        let start = panel.checkBoxes["filterImportStartEnabled"]
        let end = panel.checkBoxes["filterImportEndEnabled"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(panel.descendants(matching: .any)["filterImportStartDate"].exists)
        XCTAssertFalse(panel.descendants(matching: .any)["filterImportEndDate"].exists)
        captureDesignWindow("selection-dates-before")
        start.click()
        XCTAssertTrue(panel.descendants(matching: .any)["filterImportStartDate"].exists)
        XCTAssertFalse(panel.descendants(matching: .any)["filterImportEndDate"].exists)
        end.click()
        XCTAssertTrue(panel.descendants(matching: .any)["filterImportEndDate"].exists)
        captureDesignWindow("selection-dates")
        start.click()
        XCTAssertFalse(panel.descendants(matching: .any)["filterImportStartDate"].exists)
        XCTAssertTrue(panel.descendants(matching: .any)["filterImportEndDate"].exists)
    }

    @MainActor
    func test_tagMatchIsExclusive() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        for name in ["Blue", "Red"] {
            app.menuBars.menuBarItems[TestSystemCopy.fileMenu.text].click()
            app.menuItems[TestCopy.string("newTag") + "…"].click()
            let field = app.textFields[TestCopy.string("tagNamePlaceholder")]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.typeText(name)
            field.typeKey(.return, modifierFlags: [])
            XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        }
        app.descendants(matching: .any)["sidebar-allPhotos"].click()
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let blue = panel.buttons["#Blue"]
        XCTAssertTrue(blue.waitForExistence(timeout: 5))
        let originalSize = blue.frame.size
        captureDesignWindow("selection-tags-before")
        blue.click()
        XCTAssertTrue(blue.isSelected)
        XCTAssertEqual(blue.frame.size, originalSize)
        captureDesignWindow("selection-tags-after")
        panel.buttons["#Red"].click()
        let any = panel.radioButtons[TestCopy.string("filterTagMatchAny")]
        let all = panel.radioButtons[TestCopy.string("filterTagMatchAll")]
        XCTAssertTrue(any.waitForExistence(timeout: 4))
        XCTAssertTrue(all.isHittable)
        let before = any.value as? NSNumber
        XCTAssertEqual(before, 1)
        captureDesignWindow("selection-radio-before")
        all.click()
        XCTAssertEqual(all.value as? NSNumber, before)
        XCTAssertEqual(any.value as? NSNumber, 0)
        captureDesignWindow("selection-radio")
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertEqual(any.value as? NSNumber, before)
        XCTAssertEqual(all.value as? NSNumber, 0)
    }

    @MainActor
    private func capture(_ window: XCUIElement, _ name: String) {
        let item = XCTAttachment(screenshot: window.screenshot())
        item.name = "design-selection-" + name
        item.lifetime = .keepAlways
        add(item)
    }
}
