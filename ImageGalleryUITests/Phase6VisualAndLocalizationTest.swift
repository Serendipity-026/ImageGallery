import XCTest

final class Phase6LocalizationSmokeTest: BaseUITestCase {
    func test_mainSceneAndCommandsLaunchInEverySupportedLanguage() {
        let cases: [(language: String, appleLanguages: String, fileMenu: String, emptyHint: String)] = [
            ("zh-Hans", "(zh-Hans)", "文件", "拖入图片或调整筛选条件"),
            ("zh-Hant", "(zh-Hant)", "檔案", "拖入照片或調整篩選條件"),
            ("en", "(en)", "File", "Drag in photos or adjust the filters"),
        ]

        for testCase in cases {
            app.terminate()
            replaceLaunchArgument("-AppleLanguages", value: testCase.appleLanguages)
            replaceLaunchArgument("-uitest-language", value: testCase.language)
            app.launch()

            XCTAssertTrue(app.menuBars.menuBarItems[testCase.fileMenu].waitForExistence(timeout: 4))
            XCTAssertTrue(
                app.staticTexts[testCase.emptyHint].waitForExistence(timeout: 4),
                "Main scene should use \(testCase.language)"
            )
        }
    }

    private func replaceLaunchArgument(_ flag: String, value: String) {
        if let index = app.launchArguments.firstIndex(of: flag),
           app.launchArguments.indices.contains(index + 1) {
            app.launchArguments[index + 1] = value
        } else {
            app.launchArguments += [flag, value]
        }
    }
}

final class VisualBaselineScreenshotTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_capturePhase6BaselineMatrix() {
        let mainWindow = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 5))
        let firstCell = firstPhotoCell()
        XCTAssertTrue(firstCell.waitForExistence(timeout: 10))
        let importBanner = app.descendants(matching: .any)["importInboxBanner"]
        XCTAssertTrue(importBanner.waitForExistence(timeout: 3),
                      "Fixture import should present its result in the active Library context")
        attachScreenshot(of: mainWindow, named: "01-library-default")

        firstCell.click()
        attachScreenshot(of: mainWindow, named: "02-library-selection")

        app.menuBars.menuBarItems["ImageGallery"].click()
        app.menuItems["设置…"].click()
        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.click()
        attachScreenshot(of: settingsWindow, named: "05-settings")
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()

        let recycleBin = app.descendants(matching: .any)["sidebar-recycleBin"]
        XCTAssertTrue(recycleBin.waitForExistence(timeout: 3))
        recycleBin.click()
        XCTAssertTrue(app.staticTexts["最近删除中没有照片"].waitForExistence(timeout: 3))
        XCTAssertTrue(importBanner.waitForNonExistence(timeout: 3),
                      "Import results must dismiss when navigation leaves the active Library context")
        XCTAssertFalse(app.buttons["recycleBinToolbarEmpty"].exists)
        attachScreenshot(of: mainWindow, named: "06-recently-deleted")
    }

    func attachScreenshot(of element: XCUIElement, named name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

final class ViewerVisualBaselineScreenshotTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }
    override class var uiTestAutoOpensFixtureViewer: Bool { true }

    func test_captureViewerBaselineMatrix() {
        let mainWindow = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let importToast = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "已导入")
        ).firstMatch
        XCTAssertTrue(
            importToast.waitForNonExistence(timeout: 6),
            "Viewer baseline must be captured after transient import feedback disappears"
        )
        attachScreenshot(of: mainWindow, named: "03-viewer")

        let inspectorButton = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspectorButton.waitForExistence(timeout: 3))
        inspectorButton.click()
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        let inspectorWindow = app.dialogs["ImageGallery.PhotoInspector"]
        XCTAssertFalse(inspectorWindow.exists,
                       "Viewer details should be part of the main window")
        attachScreenshot(of: mainWindow, named: "04-viewer-inspector")
    }

    private func attachScreenshot(of element: XCUIElement, named name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

final class Phase6AppearanceBaselineTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_captureAppearanceAndAccessibilityMatrix() {
        verifyAppearancePickerIsDiscoverableAndPersistent()
        capture(arguments: ["-uitest-appearance", "light"], name: "07-aqua")
        capture(arguments: ["-uitest-appearance", "dark"], name: "08-dark-aqua")
        capture(
            arguments: ["-uitest-increase-contrast", "YES"],
            expectedState: "increaseContrast=true;reduceMotion=false",
            selectsPhoto: true,
            name: "09-increase-contrast"
        )
        capture(
            arguments: ["-uitest-reduce-motion", "YES"],
            expectedState: "increaseContrast=false;reduceMotion=true",
            selectsPhoto: true,
            opensViewer: true,
            name: "10-reduce-motion"
        )
    }

    private func verifyAppearancePickerIsDiscoverableAndPersistent() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let picker = app.descendants(matching: .any)["settingsAppearancePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        let dark = app.radioButtons["深色"]
        XCTAssertTrue(dark.waitForExistence(timeout: 3))
        dark.click()
        XCTAssertEqual(dark.value as? Int, 1, "The appearance choice must update immediately")

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()

        app.menuBars.menuBarItems["ImageGallery"].click()
        app.menuItems["设置…"].click()
        XCTAssertTrue(app.radioButtons["深色"].waitForExistence(timeout: 3))
        XCTAssertEqual(
            app.radioButtons["深色"].value as? Int,
            1,
            "The appearance choice must persist when Settings reopens"
        )
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()
    }

    private func capture(
        arguments: [String],
        expectedState: String? = nil,
        selectsPhoto: Bool = false,
        opensViewer: Bool = false,
        name: String
    ) {
        app.terminate()
        removeLaunchArgumentPair("-AppleInterfaceStyle")
        removeLaunchArgumentPair("-uitest-appearance")
        removeLaunchArgumentPair("-NSIncreaseContrast")
        removeLaunchArgumentPair("-NSReduceMotion")
        removeLaunchArgumentPair("-uitest-increase-contrast")
        removeLaunchArgumentPair("-uitest-reduce-motion")
        // BaseUITestCase has already imported the fixture into this test's
        // isolated store. Re-launching with the payload would create another
        // copy for every appearance, making the visual matrix non-deterministic.
        removeLaunchArgumentPair("-uitest-import-data")
        removeLaunchArgumentPair("-uitest-import-extension")
        removeLaunchArgumentPair("-uitest-import-count")
        app.launchArguments.append(contentsOf: arguments)
        app.launch()
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 8))
        if selectsPhoto {
            firstPhotoCell().click()
        }
        if let expectedState {
            let state = app.staticTexts["uiTestAccessibilityDisplayState"]
            XCTAssertTrue(state.waitForExistence(timeout: 3))
            let observedState = (state.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? state.label
            XCTAssertEqual(observedState, expectedState)
        }
        if opensViewer {
            firstPhotoCell().doubleClick()
            XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 3))
        }
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func removeLaunchArgumentPair(_ flag: String) {
        guard let index = app.launchArguments.firstIndex(of: flag) else { return }
        app.launchArguments.remove(at: index)
        if app.launchArguments.indices.contains(index) {
            app.launchArguments.remove(at: index)
        }
    }
}
