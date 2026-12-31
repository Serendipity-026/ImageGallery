import XCTest

class VerticalRhythmCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    class var appearance: String { "light" }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", appearance] }

    @MainActor
    func checkRhythm() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(panel.staticTexts["基础信息"].waitForExistence(timeout: 5))
        captureDesignWindow("rhythm-detail-" + type(of: self).appearance)
        let detail = panel.staticTexts
        let filename = panel.buttons["photoInfoRename"]
        XCTAssertTrue(filename.exists)
        XCTAssertFalse(filename.label.isEmpty)
        XCTAssertFalse(detail.matching(NSPredicate(format: "value == %@", filename.label)).firstMatch.exists)
        let note = panel.textFields["photoInfoNoteEditor"]
        XCTAssertTrue(note.exists)
        // Accessibility exposes the text inside the 28 pt field. Measure
        // from its center so font metrics do not change the inferred gap.
        let fieldCenter = note.frame.midY
        XCTAssertEqual(fieldCenter, detail["备注"].frame.midY, accuracy: 1)
        XCTAssertEqual(detail["备注"].frame.minX, detail["标签"].frame.minX, accuracy: 1)
        XCTAssertEqual(fieldCenter - detail["项目"].frame.midY, 12 + 8 + 14, accuracy: 1)
        XCTAssertEqual(detail["基础信息"].frame.minY - fieldCenter, 14 + 24, accuracy: 1)
        XCTAssertEqual(detail["标签"].frame.midY - detail["色标"].frame.midY, 32, accuracy: 1)
        print("DS-03.2", detail["整理"].frame, detail["基础信息"].frame, detail["文件位置"].frame)

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 5))
        let item = XCTAttachment(screenshot: settings.screenshot())
        item.name = "rhythm-settings-" + type(of: self).appearance
        item.lifetime = .keepAlways
        add(item)
        let labels = settings.staticTexts
        assertGap(labels["settingsPaneTitle"], labels["日常偏好"], 16)
        // A 16 pt text line is centered in the 28 pt control row.
        assertGap(labels["日常偏好"], labels["语言 / Language"], 8 + 6)
        assertGap(labels["下次启动时，所有窗口和菜单将使用所选语言。"], labels["外观"], 12 + 6)
        assertGap(labels["“跟随系统”会随 macOS 自动切换。"], labels["默认行为"], 20)
        let hints = labels.matching(NSPredicate(format: "value == %@", "更改立即应用于图库。"))
        XCTAssertEqual(hints.count, 1)
        assertGap(hints.firstMatch, labels["高级"], 20)
        assertGap(labels["在「图库」显示诊断工具，在「查看」显示缓存质量。"], labels["恢复设置"], 32)
        assertGap(labels["恢复设置"], labels["所有偏好设置"], 8 + 6)
    }

    @MainActor
    private func assertGap(_ above: XCUIElement, _ below: XCUIElement, _ expected: CGFloat, line: UInt = #line) {
        XCTAssertTrue(above.exists, line: line)
        XCTAssertTrue(below.exists, line: line)
        let gap = below.frame.minY - above.frame.maxY
        print("DS-03.2", above.frame, below.frame, gap)
        XCTAssertEqual(gap, expected, accuracy: 1, line: line)
    }
}

final class VerticalRhythmUITest: VerticalRhythmCase, @unchecked Sendable {
    @MainActor
    func test_settingsAndInspectorSpacing() { checkRhythm() }
}

final class DarkVerticalRhythmUITest: VerticalRhythmCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    func test_settingsAndInspectorSpacing() { checkRhythm() }
}
