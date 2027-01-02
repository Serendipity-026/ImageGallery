import XCTest

final class MarkdownInteractionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-narrow-window", "1", "-uitest-reduce-motion", "true"]
    }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text = """
            # Reading notes

            [Jump to results](#results) · [Documentation](https://example.org)

            ```swift
            let documents = library.files.filter { $0.isReadable && $0.lastOpened != nil }
            print(documents.count)
            ```

            | File name | Format | Revision | Last opened | Location | Status | Original location | Last modified | Collection name |
            | :--- | :--- | ---: | :--- | :--- | :--- | :--- | :--- | :--- |
            | Field notes | Markdown | 12 | December 18 | Archive | Ready | Notes and research | December 16 | Project notes |
            | Contact sheet | PDF | 8 | December 21 | Library | Ready | Reference library | December 19 | Contact sheets |

            """ + (1...35).map { "\nSection \($0) — text for a reading position.\n" }.joined() + "\n## Results\n\n"
            + String(repeating: "The end of the document.\n\n", count: 15) + "End of notes"
        return (Data(text.utf8), "md")
    }

    @MainActor
    func test_readingKeysAfterTextSelection() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let title = app.staticTexts["Reading notes"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let initial = title.frame.height
        app.typeKey("+", modifierFlags: .command)
        XCTAssertGreaterThan(title.frame.height, initial)
        app.typeKey("0", modifierFlags: [.option, .command])
        XCTAssertEqual(title.frame.height, initial, accuracy: 1)
        title.doubleClick()
        app.typeKey(.space, modifierFlags: [])
        XCTAssertFalse(title.isHittable)
        app.typeKey(.space, modifierFlags: .shift)
        XCTAssertTrue(title.isHittable)
        app.typeKey(.end, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["End of notes"].isHittable)
        app.typeKey(.home, modifierFlags: [])
        XCTAssertTrue(title.isHittable)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.isSelected)
    }

    @MainActor
    func test_codeSelectionAndLocalLink() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let title = app.staticTexts["Reading notes"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(app.buttons[TestCopy.string("copyCode")].waitForExistence(timeout: 3))
        let code = window.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.55))
        code.doubleClick()
        captureDesignWindow("markdown-selected")
        code.rightClick()
        XCTAssertTrue(app.menuItems[TestSystemCopy.copyMenuItem.text].firstMatch.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        let middle = app.staticTexts["Revision"]
        let start = middle.frame.minX
        let baseline = title.frame.minY
        middle.scroll(byDeltaX: 220, deltaY: 0)
        XCTAssertLessThan(middle.frame.minX, start)
        XCTAssertEqual(title.frame.minY, baseline, accuracy: 1)
        captureDesignWindow("markdown-table")
        app.links["#results"].click()
        let results = app.staticTexts["Results"]
        XCTAssertTrue(results.waitForExistence(timeout: 4))
        XCTAssertTrue(results.isHittable)
        captureDesignWindow("markdown-heading")
    }

    @MainActor
    func test_zoomKeepsTheReadingLineNearCenter() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        XCTAssertTrue(app.staticTexts["Reading notes"].waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 750)
        let sections = (1...35).map { app.staticTexts["Section \($0) — text for a reading position."] }
        let middle = window.frame.midY
        guard
            let line = sections.filter({ $0.exists && $0.isHittable }).min(by: {
                abs($0.frame.midY - middle) < abs($1.frame.midY - middle)
            })
        else { return XCTFail("Expected a visible paragraph") }
        let y = line.frame.midY
        let height = line.frame.height
        captureDesignWindow("zoom-line-start")
        app.typeKey("+", modifierFlags: .command)
        app.typeKey("+", modifierFlags: .command)
        XCTAssertTrue(line.isHittable)
        XCTAssertGreaterThan(line.frame.height, height)
        XCTAssertEqual(line.frame.midY, y, accuracy: 28)
        captureDesignWindow("zoom-line-larger")
        app.typeKey("-", modifierFlags: .command)
        app.typeKey("0", modifierFlags: [.option, .command])
        XCTAssertEqual(line.frame.height, height, accuracy: 1)
        XCTAssertEqual(line.frame.midY, y, accuracy: 12)
        captureDesignWindow("zoom-line-fit")
    }

    @MainActor
    func test_zoomAndResume() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let title = app.staticTexts["Reading notes"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let original = title.frame.height
        captureDesignWindow("markdown-interactive")
        app.typeKey("-", modifierFlags: .command)
        XCTAssertLessThan(title.frame.height, original)
        captureDesignWindow("markdown-zoom")
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 600)
        let section = app.staticTexts["Section 14 — text for a reading position."]
        XCTAssertTrue(section.isHittable)
        let previousFrame = section.frame
        captureDesignWindow("markdown-before")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        captureDesignWindow("markdown-resume")
        XCTAssertFalse(title.isHittable)
        XCTAssertTrue(section.isHittable)
        XCTAssertEqual(section.frame.height, previousFrame.height, accuracy: 1)
        XCTAssertEqual(section.frame.minY, previousFrame.minY, accuracy: 40)
    }
}

final class PDFInteractionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "true"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }

    @MainActor
    func test_continuousZoomAcrossPageBreak() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let first = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 1, 2)]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        let paper = window.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
        paper.scroll(byDeltaX: 0, deltaY: 850)
        captureDesignWindow("read-pdf-break")
        app.typeKey("+", modifierFlags: .command)
        captureDesignWindow("read-pdf-enlarged")
        app.typeKey("-", modifierFlags: .command)
        captureDesignWindow("read-pdf-reduced")
        paper.scroll(byDeltaX: 0, deltaY: 3000)
        XCTAssertTrue(
            app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(
                timeout: 5))
        paper.scroll(byDeltaX: 0, deltaY: -3000)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
    }

    @MainActor
    func test_readingKeysOnContinuousPDF() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let first = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 1, 2)]
        let second = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.typeKey("+", modifierFlags: .command)
        app.typeKey("0", modifierFlags: [.option, .command])
        app.typeKey(.space, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(second.waitForExistence(timeout: 4))
        app.typeKey(.space, modifierFlags: .shift)
        app.typeKey(.space, modifierFlags: .shift)
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        app.typeKey(.end, modifierFlags: [])
        XCTAssertTrue(second.waitForExistence(timeout: 4))
        app.typeKey(.home, modifierFlags: [])
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.isSelected)
    }

    @MainActor
    func test_resumeSecondPage() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        app.typeKey("+", modifierFlags: .command)
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 3000)
        let second = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        captureDesignWindow("pdf-before")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        captureDesignWindow("pdf-resume")
    }
}
