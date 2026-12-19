#if DEBUG
import XCTest

final class DesignGalleryUITest: XCTestCase {
    func test_disabledChoicesKeepSelectionAndGeometry() {
        continueAfterFailure = false
        let run = UITestIsolation()
        let app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        run.configure(app)
        app.launchArguments += ["--design-gallery", "--gallery-capture", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        defer { app.terminate(); run.clearDefaults() }
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 6))
        let all = window.descendants(matching: .any)
        window.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: 900)
        let controls = [all["gallerySwitch"], all["galleryCheckbox"], window.radioButtons["任一标签"],
                        all["gallerySegments"].buttons["浅色"]]
        for control in controls { XCTAssertTrue(control.isEnabled) }
        let frames = controls.map(\.frame)
        let values = controls.map { $0.value as? NSNumber }
        XCTAssertTrue(controls[3].isSelected)
        all["galleryDisabled"].click()
        for (index, control) in controls.enumerated() {
            XCTAssertFalse(control.isEnabled)
            XCTAssertEqual(control.frame, frames[index])
            XCTAssertEqual(control.value as? NSNumber, values[index])
        }
        XCTAssertTrue(controls[3].isSelected)
        let item = XCTAttachment(screenshot: window.screenshot())
        item.name = "design-selection-disabled"
        item.lifetime = .keepAlways
        add(item)
        all["galleryDisabled"].click()
        for control in controls { XCTAssertTrue(control.isEnabled) }
    }

    func test_isolatedComponentsAndKeyboard() {
        continueAfterFailure = false
        let run = UITestIsolation()
        let app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        run.configure(app)
        app.launchArguments += ["--design-gallery", "--gallery-capture", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        defer { app.terminate(); run.clearDefaults() }
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 6))
        XCTAssertFalse(app.windows["ImageGallery.MainWindow"].exists)
        let all = window.descendants(matching: .any)
        let note = all["galleryNote"]
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        func capture(_ name: String) {
            let item = XCTAttachment(screenshot: window.screenshot())
            item.name = "gallery-" + name
            item.lifetime = .keepAlways
            add(item)
        }
        capture("light")
        note.click()
        app.typeText("Field")
        capture("focus")
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [.shift])
        app.typeText("2")
        XCTAssertTrue((note.value as? String)?.contains("2") == true)
        let template = app.textFields["galleryTemplate"]
        template.click()
        app.typeText("/")
        let invalid = window.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", "模板不能", "模板不能")).firstMatch
        XCTAssertTrue(invalid.waitForExistence(timeout: 3))
        app.typeKey(.tab, modifierFlags: [])
        XCTAssertTrue(invalid.exists)
        capture("invalid")
        app.typeKey(.tab, modifierFlags: [.shift])
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Alpine_{n}")
        XCTAssertEqual(template.value as? String, "Alpine_{n}")
        XCTAssertTrue(invalid.waitForNonExistence(timeout: 3))
        // Leave the editor before clicking through the transient macOS input-source indicator.
        app.typeKey(.tab, modifierFlags: [])
        window.buttons["galleryRating-4"].click()
        window.buttons["galleryColor-red"].click()
        let chip = window.buttons["galleryTag-35 mm"]
        chip.click()
        XCTAssertTrue(chip.isSelected)
        let dialog = window.buttons["galleryDialog"]
        let original = dialog.frame
        XCTAssertGreaterThanOrEqual(original.height, 28)
        all["galleryDisabled"].click()
        XCTAssertEqual(dialog.frame, original)
        XCTAssertFalse(dialog.isEnabled)
        XCTAssertFalse(template.isEnabled)
        capture("disabled")
        all["galleryDisabled"].click()
        dialog.click()
        let cancel = app.buttons["galleryCancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 3))
        capture("dialog")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
        XCTAssertTrue(chip.isSelected)
        all["galleryDark"].click()
        capture("dark")
        all["galleryContrast"].click()
        all["galleryCompact"].click()
        all["galleryReduceMotion"].click()
        let start = window.buttons["galleryProgress"]
        let risk = window.buttons["galleryError"]
        let idleFrame = start.frame
        let riskFrame = risk.frame
        XCTAssertEqual(riskFrame.midY, idleFrame.midY, accuracy: 1)
        start.click()
        XCTAssertTrue(all["galleryLoading"].waitForExistence(timeout: 3))
        XCTAssertFalse(start.isEnabled)
        XCTAssertEqual(start.frame, idleFrame)
        XCTAssertEqual(risk.frame, riskFrame)
        capture("progress")
        window.buttons["galleryCancelProgress"].click()
        XCTAssertTrue(all["galleryIdle"].waitForExistence(timeout: 3))
        XCTAssertTrue(start.isEnabled)
        XCTAssertEqual(start.frame, idleFrame)
        risk.click()
        XCTAssertTrue(all["galleryFailure"].waitForExistence(timeout: 3))
        capture("contrast")
        all["galleryLanguage"].click()
        app.menuItems["English"].firstMatch.click()
        XCTAssertTrue(window.staticTexts["Filter"].waitForExistence(timeout: 3))
        capture("english")
        all["galleryLanguage"].click()
        app.menuItems["繁體中文"].firstMatch.click()
        XCTAssertTrue(window.staticTexts["篩選"].waitForExistence(timeout: 3))
        capture("traditional")
        window.buttons["storageErrorDismiss"].click()
        XCTAssertTrue(all["galleryIdle"].waitForExistence(timeout: 3))
        risk.click()
        window.buttons["storageErrorRetry"].click()
        XCTAssertTrue(all["galleryRecovered"].waitForExistence(timeout: 3))
        capture("recovered")
        XCTAssertTrue(all["galleryIdle"].waitForExistence(timeout: 5))
    }
}
#endif
