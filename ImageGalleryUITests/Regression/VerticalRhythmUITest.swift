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
        XCTAssertTrue(panel.staticTexts[TestCopy.string("inspectorSectionBasic")].waitForExistence(timeout: 5))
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
        XCTAssertEqual(fieldCenter, detail[TestCopy.string("inspectorLabelNote")].frame.midY, accuracy: 1)
        XCTAssertEqual(detail[TestCopy.string("inspectorLabelNote")].frame.minX, detail[TestCopy.string("inspectorLabelTags")].frame.minX, accuracy: 1)
        XCTAssertEqual(fieldCenter - detail[TestCopy.string("sidebarSectionAlbums")].frame.midY, 12 + 8 + 14, accuracy: 1)
        XCTAssertEqual(detail[TestCopy.string("inspectorSectionBasic")].frame.minY - fieldCenter, 14 + 24, accuracy: 1)
        XCTAssertEqual(detail[TestCopy.string("inspectorLabelTags")].frame.midY - detail[TestCopy.string("colorLabel")].frame.midY, 32, accuracy: 1)
        print("DS-03.2", detail[TestCopy.string("inspectorSectionAlbum")].frame, detail[TestCopy.string("inspectorSectionBasic")].frame, detail[TestCopy.string("inspectorSectionLocation")].frame)

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 5))
        let item = XCTAttachment(screenshot: settings.screenshot())
        item.name = "rhythm-settings-" + type(of: self).appearance
        item.lifetime = .keepAlways
        add(item)
        let labels = settings.staticTexts
        assertGap(labels["settingsPaneTitle"], labels[TestCopy.string("settingsGroupInterface")], 16)
        // A 16 pt text line is centered in the 28 pt control row.
        assertGap(labels[TestCopy.string("settingsGroupInterface")], labels[TestCopy.string("settingsLanguageTitle")], 8 + 6)
        assertGap(labels[TestCopy.string("settingsLanguageSubtitle")], labels[TestCopy.string("settingsAppearanceLabel")], 12 + 6)
        assertGap(labels[TestCopy.string("settingsAppearanceSubtitle")], labels[TestCopy.string("settingsGroupDefaultBehavior")], 20)
        let hints = labels.matching(NSPredicate(format: "value == %@", TestCopy.string("settingsDefaultBehaviorSubtitle")))
        XCTAssertEqual(hints.count, 1)
        assertGap(hints.firstMatch, labels[TestCopy.string("settingsAdvancedTitle")], 20)
        assertGap(labels[TestCopy.string("settingsShowAdvancedSettingsSubtitle")], labels[TestCopy.string("settingsCategoryRecovery")], 32)
        assertGap(labels[TestCopy.string("settingsCategoryRecovery")], labels[TestCopy.string("settingsResetAllLabel")], 8 + 6)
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
