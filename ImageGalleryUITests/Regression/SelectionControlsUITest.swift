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
        let light = group.buttons["浅色"]
        let dark = group.buttons["深色"]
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
        settings.buttons["查看"].click()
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
            app.menuBars.menuBarItems["文件"].click()
            app.menuItems["新建标签…"].click()
            let field = app.textFields["标签名称"]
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
        let any = panel.radioButtons["任一标签"]
        let all = panel.radioButtons["全部标签"]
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
