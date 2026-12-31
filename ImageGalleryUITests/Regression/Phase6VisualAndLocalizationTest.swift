import XCTest

final class Phase6LocalizationSmokeTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_mainSceneAndCommandsLaunchInEverySupportedLanguage() {
        let cases: [(language: String, appleLanguages: String, fileMenu: String, emptyHint: String, importAction: String)] = [
            ("zh-Hans", "(zh-Hans)", "文件", "拖入文件或文件夹，也可按 ⌘O 导入。\n图库保存副本，原文件不变。", "导入文件"),
            ("zh-Hant", "(zh-Hant)", "檔案", "拖入檔案或按 ⌘O 匯入。檔案會複製到圖庫，原始檔案會留在原處。", "匯入媒體"),
            ("en", "(en)", "File", "Drag files here or press ⌘O. Files are copied into the library. Originals stay in place.", "Import Media"),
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
            XCTAssertTrue(app.buttons[testCase.importAction].waitForExistence(timeout: 4))
            captureDesignWindow("empty-" + testCase.language)
            app.typeKey("o", modifierFlags: .command)
            let panel = app.dialogs["open-panel"]
            XCTAssertTrue(panel.waitForExistence(timeout: 5))
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
        }
    }

    @MainActor
    override class var uiTestImportFixtureCount: Int { 2 }

    @MainActor
    func test_simplifiedConfirmation() {
        checkConfirmation("zh-Hans", single: "将 1 项移到「最近删除」？", multiple: "将 2 项移到「最近删除」？",
                          message: "可在 30 天内从「最近删除」恢复，之后将永久删除。", action: "移到最近删除")
    }

    @MainActor
    func test_traditionalConfirmation() {
        checkConfirmation("zh-Hant", single: "將 1 項移到「最近刪除」？", multiple: "將 2 項移到「最近刪除」？",
                          message: "可在 30 天內從「最近刪除」復原，之後將永久刪除。", action: "移到最近刪除")
    }

    @MainActor
    func test_englishConfirmation() {
        checkConfirmation("en", single: "Move 1 item to Recently Deleted?", multiple: "Move 2 items to Recently Deleted?",
                          message: "You have 30 days to restore your selection before permanent deletion.",
                          action: "Move to Recently Deleted")
    }

    @MainActor
    func test_englishWorkspace() {
        checkWorkspace("en", locale: "en_US", appearance: "light", basic: "Basic Information",
                       scope: "Changes apply to all selected items.",
                       hint: "Changes apply immediately to the library window.")
    }

    @MainActor
    func test_traditionalWorkspace() {
        checkWorkspace("zh-Hant", locale: "zh_TW", appearance: "dark", basic: "基礎資訊",
                       scope: "修改將套用到所有已選素材。", hint: "變更立即套用至圖庫。")
    }

    @MainActor
    func test_simplifiedWorkspace() {
        checkWorkspace("zh-Hans", locale: "zh_CN", appearance: "light", basic: "基础信息",
                       scope: "修改将应用到所有已选素材。", hint: "更改立即应用于图库。")
    }

    @MainActor
    private func checkWorkspace(_ language: String, locale: String, appearance: String,
                                basic: String, scope: String, hint: String) {
        app.terminate()
        replaceLaunchArgument("-AppleLanguages", value: "(" + language + ")")
        replaceLaunchArgument("-AppleLocale", value: locale)
        replaceLaunchArgument("-uitest-language", value: language)
        replaceLaunchArgument("-uitest-appearance", value: appearance)
        configureUIImportFixture()
        app.launch()

        let first = firstPhotoCell()
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertEqual(photoCellCount(), 2)
        let grid = app.scrollViews["nativePhotoGrid"]
        let originalWidth = grid.frame.width
        first.click()
        app.typeKey("a", modifierFlags: .command)
        app.buttons["libraryToolbarSelectionInfo"].click()
        let batch = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        let warning = batch.staticTexts[scope]
        XCTAssertTrue(warning.waitForExistence(timeout: 4))
        XCTAssertTrue(batch.frame.contains(warning.frame))
        let close = batch.buttons["batchPhotoInfoInspectorClose"]
        XCTAssertTrue(close.isHittable)
        XCTAssertLessThanOrEqual(close.frame.maxY, warning.frame.minY)
        captureDesignWindow("batch-" + language)
        close.click()
        XCTAssertTrue(batch.waitForNonExistence(timeout: 3))
        XCTAssertEqual(grid.frame.width, originalWidth, accuracy: 1)

        first.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(panel.staticTexts[basic].waitForExistence(timeout: 4))
        let filename = panel.buttons["photoInfoRename"]
        XCTAssertTrue(filename.isHittable)
        XCTAssertTrue(panel.frame.contains(filename.frame))
        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains(filename.label))
        XCTAssertTrue(panel.buttons["photoInfoInspectorClose"].isHittable)
        captureDesignWindow("details-" + language)

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        let reset = settings.buttons["settingsResetAllButton"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        let hints = settings.staticTexts.matching(NSPredicate(format: "value == %@", hint))
        XCTAssertEqual(hints.count, 1)
        XCTAssertTrue(settings.frame.contains(hints.firstMatch.frame))
        XCTAssertLessThan(hints.firstMatch.frame.maxY, reset.frame.minY)
        if language == "en" {
            let picker = settings.descendants(matching: .any)["settingsAppearancePicker"]
            let options = ["System", "Light", "Dark"].map { picker.buttons[$0] }
            for option in options {
                XCTAssertTrue(option.isHittable)
                XCTAssertTrue(picker.frame.contains(option.frame))
            }
        }
        attachBaselineScreenshot(of: settings, named: "design-general-" + language)
    }

    @MainActor
    private func checkConfirmation(_ language: String, single: String, multiple: String, message: String, action: String) {
        app.terminate()
        replaceLaunchArgument("-AppleLanguages", value: "(" + language + ")")
        replaceLaunchArgument("-uitest-language", value: language)
        configureUIImportFixture()
        app.launch()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        XCTAssertEqual(photoCellCount(), 2)
        firstPhotoCell().click()
        for title in [single, multiple] {
            if title == multiple { app.typeKey("a", modifierFlags: .command) }
            app.typeKey(.delete, modifierFlags: [])
            let button = app.buttons["confirmRecycleDelete"]
            XCTAssertTrue(button.waitForExistence(timeout: 4))
            XCTAssertEqual(button.label, action)
            let heading = app.staticTexts["appDialogTitle"]
            XCTAssertTrue(heading.label == title || heading.value as? String == title, heading.debugDescription)
            XCTAssertTrue(app.staticTexts[message].exists)
            if title == multiple { captureDesignWindow("confirmation-" + language) }
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(button.waitForNonExistence(timeout: 3))
            XCTAssertEqual(photoCellCount(), 2)
        }
    }

    @MainActor
    private func replaceLaunchArgument(_ flag: String, value: String) {
        if let index = app.launchArguments.firstIndex(of: flag),
           app.launchArguments.indices.contains(index + 1) {
            app.launchArguments[index + 1] = value
        } else {
            app.launchArguments += [flag, value]
        }
    }
}

final class VisualBaselineScreenshotTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    func test_capturePhase6BaselineMatrix() {
        let mainWindow = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 5))
        let firstCell = firstPhotoCell()
        XCTAssertTrue(firstCell.waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["importInboxBanner"].exists,
                       "Fixture import should not add a result banner above the Library content")
        attachBaselineScreenshot(of: mainWindow, named: "01-library-default")

        firstCell.click()
        attachBaselineScreenshot(of: mainWindow, named: "02-library-selection")

        app.menuBars.menuBarItems["ImageGallery"].click()
        app.menuItems["设置…"].click()
        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.click()
        attachBaselineScreenshot(of: settingsWindow, named: "05-settings")
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()

        let recycleBin = app.descendants(matching: .any)["sidebar-recycleBin"]
        XCTAssertTrue(recycleBin.waitForExistence(timeout: 3))
        recycleBin.click()
        XCTAssertTrue(app.staticTexts["最近删除为空"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["recycleBinToolbarEmpty"].exists)
        attachBaselineScreenshot(of: mainWindow, named: "06-recently-deleted")
    }

}

final class ViewerVisualBaselineScreenshotTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    override class var uiTestAutoOpensFixtureViewer: Bool { true }

    @MainActor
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
        attachBaselineScreenshot(of: mainWindow, named: "03-viewer")

        let inspectorButton = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspectorButton.waitForExistence(timeout: 3))
        inspectorButton.click()
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        let inspectorWindow = app.dialogs["ImageGallery.PhotoInspector"]
        XCTAssertFalse(inspectorWindow.exists,
                       "Viewer details should be part of the main window")
        attachBaselineScreenshot(of: mainWindow, named: "04-viewer-inspector")
    }

}

final class Phase6AppearanceBaselineTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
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

    @MainActor
    private func verifyAppearancePickerIsDiscoverableAndPersistent() {
        app.menuBars.menuBarItems["ImageGallery"].click()
        let settingsCommand = app.menuItems["设置…"]
        XCTAssertTrue(settingsCommand.waitForExistence(timeout: 3))
        settingsCommand.click()

        let picker = app.descendants(matching: .any)["settingsAppearancePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        let dark = picker.buttons["深色"]
        XCTAssertTrue(dark.waitForExistence(timeout: 3))
        dark.click()
        XCTAssertTrue(dark.isSelected, "The appearance choice must update immediately")

        let settingsWindow = app.windows
            .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
            .firstMatch
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 3))
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()

        app.menuBars.menuBarItems["ImageGallery"].click()
        app.menuItems["设置…"].click()
        XCTAssertTrue(picker.buttons["深色"].waitForExistence(timeout: 3))
        XCTAssertTrue(
            dark.isSelected,
            "The appearance choice must persist when Settings reopens"
        )
        settingsWindow.buttons[XCUIIdentifierCloseWindow].click()
    }

    @MainActor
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
        // Automated app termination removes the store. Reimport on each launch.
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

    @MainActor
    private func removeLaunchArgumentPair(_ flag: String) {
        guard let index = app.launchArguments.firstIndex(of: flag) else { return }
        app.launchArguments.remove(at: index)
        if app.launchArguments.indices.contains(index) {
            app.launchArguments.remove(at: index)
        }
    }
}
