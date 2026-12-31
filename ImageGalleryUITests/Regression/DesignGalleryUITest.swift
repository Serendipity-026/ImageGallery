#if DEBUG
import XCTest

nonisolated final class DesignGalleryUITest: XCTestCase {
    @MainActor
    func test_matrixLanguagesAppearanceAndKeyboard() {
        continueAfterFailure = false
        let run = UITestIsolation()
        let app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        run.configure(app)
        app.launchArguments += ["--design-gallery", "--gallery-capture", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        defer { app.terminate(); run.clearDefaults() }
        let window = app.windows["designGalleryWindow"]
        let all = window.descendants(matching: .any)
        XCTAssertTrue(all["galleryMatrix"].waitForExistence(timeout: 6))
        all["galleryMatrix"].click()
        let live = all["liveColumn"]
        let locked = all["lockedColumn"]
        XCTAssertTrue(live.waitForExistence(timeout: 4))
        let segments = all["liveSegments"]
        let mirror = all["lockedSegments"]
        let tag = window.buttons["liveTag"]
        let start = window.buttons["liveStart"]
        for suffix in ["Template", "Switch", "Date", "Tag", "Start", "Rating-3"] {
            XCTAssertTrue(all["live" + suffix].isEnabled, suffix)
            XCTAssertFalse(all["locked" + suffix].isEnabled, suffix)
        }
        func capture(_ name: String) {
            let item = XCTAttachment(screenshot: window.screenshot())
            item.name = "matrix-" + name
            item.lifetime = .keepAlways
            add(item)
        }
        capture("initial")
        let dark = segments.buttons["深色"]
        let frame = dark.frame
        dark.hover()
        XCTAssertFalse(dark.isSelected)
        XCTAssertEqual(dark.frame, frame)
        capture("hover")
        live.radioButtons["全部标签"].click()
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertEqual(locked.radioButtons["任一标签"].value as? NSNumber, 1)
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertEqual(locked.radioButtons["全部标签"].value as? NSNumber, 1)
        segments.buttons["浅色"].click()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(mirror.buttons["深色"].isSelected)
        capture("keyboard")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(mirror.buttons["浅色"].isSelected)
        tag.click()
        XCTAssertFalse(window.buttons["lockedTag"].isSelected)
        window.buttons["liveRating-4"].click()
        XCTAssertTrue(window.buttons["lockedRating-4"].isSelected)
        window.buttons["liveRating-4"].click()
        XCTAssertFalse(window.buttons["lockedRating-4"].isSelected)
        all["liveSwitch"].click()
        all["liveDate"].click()
        for suffix in ["Switch", "Date"] {
            let value = all["live" + suffix].value as? NSNumber
            XCTAssertNotNil(value)
            XCTAssertEqual(value, all["locked" + suffix].value as? NSNumber)
        }
        let field = window.textFields["liveTemplate"]
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        XCTAssertFalse(start.isEnabled)
        app.typeText("/")
        XCTAssertFalse(start.isEnabled)
        capture("invalid")
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Lake_{n}")
        XCTAssertTrue(start.isEnabled)
        let original = start.frame
        start.click()
        XCTAssertFalse(start.isEnabled)
        XCTAssertEqual(original, start.frame)
        capture("loading")
        window.buttons["liveCancel"].click()
        XCTAssertTrue(start.isEnabled)
        all["galleryReduceMotion"].click()
        for (index, language) in ["简体中文", "繁體中文", "English"].enumerated() {
            if index > 0 {
                all["galleryLanguage"].click()
                app.menuItems[language].firstMatch.click()
            }
            let light = ["浅色", "淺色", "Light"][index]
            let option = ["全部标签", "全部標籤", "All Tags"][index]
            for (step, toggle) in ["", "galleryCompact", "galleryDark", "galleryCompact"].enumerated() {
                if !toggle.isEmpty { all[toggle].click() }
                if step == 1 { all["galleryOpaque"].click() }
                if step == 2 { all["galleryContrast"].click() }
                if step == 3 { all["galleryOpaque"].click() }
                XCTAssertEqual(window.buttons["liveRating-1"].label, ["1 星", "1 星", "1 star"][index])
                XCTAssertTrue(segments.buttons[light].isSelected)
                XCTAssertTrue(mirror.buttons[light].isSelected)
                XCTAssertEqual(live.radioButtons[option].value as? NSNumber, 1)
                XCTAssertFalse(locked.radioButtons[option].isEnabled)
                XCTAssertEqual(live.frame.width, locked.frame.width, accuracy: 1)
                XCTAssertLessThan(live.frame.maxX, locked.frame.minX)
                XCTAssertTrue(window.frame.contains(locked.frame))
                XCTAssertEqual(live.frame.width, (step == 1 || step == 2) ? 302 : 427, accuracy: 1)
                if step > 0 {
                    let title = step == 1 ? "反馈底色 · 不透明" : "反馈底色 · 增强对比度"
                    let material = all["matrixMaterial"]
                    XCTAssertTrue(material.label == title || material.value as? String == title, material.debugDescription)
                }
                capture("\(index)-\(step)")
            }
            all["galleryDark"].click()
            all["galleryContrast"].click()
        }
    }

    @MainActor
    func test_foundationsShowBothColumnsAndReturnToComponents() {
        continueAfterFailure = false
        let run = UITestIsolation()
        let app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        run.configure(app)
        app.launchArguments += ["--design-gallery", "--gallery-capture", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        defer { app.terminate(); run.clearDefaults() }
        let window = app.windows.firstMatch
        let all = window.descendants(matching: .any)
        XCTAssertTrue(all["galleryFoundations"].waitForExistence(timeout: 6))
        all["galleryFoundations"].click()
        let tabs = all["galleryFoundationSections"]
        for mode in ["light", "dark-compact"] {
            if mode != "light" {
                all["galleryDark"].click()
                all["galleryCompact"].click()
            }
            for (title, key) in [("色板", "Colors"), ("字阶与间距", "Type"), ("图标、圆角与阴影", "Shape")] {
                tabs.radioButtons[title].click()
                let sample = all["foundation" + key]
                XCTAssertTrue(sample.waitForExistence(timeout: 3))
                let current = sample.staticTexts.matching(identifier: "foundationCurrent").firstMatch
                let candidate = sample.staticTexts.matching(identifier: "foundationCandidate").firstMatch
                XCTAssertLessThan(current.frame.maxX, candidate.frame.minX)
                XCTAssertTrue(window.frame.contains(sample.frame))
                let light = mode == "light"
                switch key {
                case "Colors":
                    XCTAssertTrue(sample.staticTexts[light ? "#B77452" : "#C88864"].exists)
                    XCTAssertTrue(sample.staticTexts[light ? "#B77750" : "#C98C65"].exists)
                case "Type":
                    XCTAssertTrue(sample.staticTexts["32"].exists)
                    XCTAssertTrue(sample.staticTexts["13  半粗"].exists)
                default:
                    XCTAssertTrue(sample.staticTexts["16"].exists)
                    XCTAssertTrue(sample.staticTexts[light ? "8   0   3   15%" : "12   0   3   40%"].exists)
                }
                let shot = XCTAttachment(screenshot: window.screenshot())
                shot.name = "foundations-" + key + "-" + mode
                shot.lifetime = .keepAlways
                add(shot)
            }
        }
        all["galleryComponents"].click()
        XCTAssertTrue(all["galleryNote"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.windows["ImageGallery.MainWindow"].exists)
    }

    @MainActor
    func test_densitySamplesKeepCommonWidth() {
        continueAfterFailure = false
        let run = UITestIsolation()
        let app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        run.configure(app)
        app.launchArguments += ["--design-gallery", "--gallery-capture", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        defer { app.terminate(); run.clearDefaults() }
        let window = app.windows.firstMatch
        let all = window.descendants(matching: .any)
        let toggle = all["galleryDensity"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        toggle.click()
        for mode in ["light", "dark-compact"] {
            if mode != "light" {
                all["galleryDark"].click()
                all["galleryCompact"].click()
            }
            let frames = [4, 8, 12].map { all["galleryDensity-\($0)"].frame }
            XCTAssertLessThan(frames[0].height, frames[1].height)
            XCTAssertLessThan(frames[1].height, frames[2].height)
            XCTAssertEqual(frames[0].width, frames[2].width, accuracy: 1)
            XCTAssertFalse(frames[0].intersects(frames[1]))
            XCTAssertFalse(frames[1].intersects(frames[2]))
            print("DS08|\(mode)|\(frames)")
            let shot = XCTAttachment(screenshot: window.screenshot())
            shot.name = "density-" + mode
            shot.lifetime = .keepAlways
            add(shot)
        }
        toggle.click()
        XCTAssertTrue(all["galleryNote"].waitForExistence(timeout: 3))
    }

    @MainActor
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

    @MainActor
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
