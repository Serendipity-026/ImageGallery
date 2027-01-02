import XCTest

final class SharedTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }

    @MainActor
    func test_switchingPhotosReturnsToTheNewSelectionWithoutOldOverlay() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        // Recycled accessibility nodes can have empty frames and no label.
        func cell(_ name: String) -> XCUIElement {
            cells.matching(NSPredicate(format: "label == %@", name)).firstMatch
        }
        let first = cell("import-fixture-1.png")
        let second = cell("import-fixture-2.png")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        let id = second.identifier
        let origin = second.frame
        XCTAssertFalse(origin.isEmpty)
        first.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.title.contains("1 / 3"), window.title)
        app.typeKey(.rightArrow, modifierFlags: [])
        expectation(for: NSPredicate(format: "title CONTAINS '2 / 3'"), evaluatedWith: window)
        waitForExpectations(timeout: 4)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(second.waitForExistence(timeout: 4))
        captureDesignWindow("flight-new-selection")
        print("DS074 returned \(second.label) \(origin) -> \(second.frame) \(String(describing: second.value))")
        XCTAssertEqual(second.identifier, id)
        XCTAssertTrue(second.isSelected)
        XCTAssertTrue(String(describing: second.value).contains(TestCopy.string("a11yPhotoKeyboardFocused")))
        XCTAssertEqual(second.frame, origin)
        let state = app.staticTexts["uiTestSharedTransitionState"]
        XCTAssertTrue((state.value as? String)?.contains("source=false,destination=false") == true)
    }

    @MainActor
    func test_mouseReturnThenKeyboardReopenStartsFreshFlight() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let origin = cell.frame
        let state = app.staticTexts["uiTestSharedTransitionState"]
        let back = app.buttons["viewerToolbarBack"]
        for generation in 1...2 {
            if generation == 1 { cell.doubleClick() } else { app.typeKey(.return, modifierFlags: []) }
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            let opened = "overlay=true,frame=true,reverse=false,generation=\(generation)"
            expectation(for: NSPredicate(format: "value CONTAINS %@", opened), evaluatedWith: state)
            waitForExpectations(timeout: 4)
            if generation == 1 { back.click() } else { app.typeKey(.escape, modifierFlags: []) }
            expectation(for: NSPredicate(format: "value CONTAINS 'source=false,destination=false' AND value CONTAINS 'reverse=true' AND value CONTAINS 'visible=false'"), evaluatedWith: state)
            waitForExpectations(timeout: 4)
            XCTAssertTrue(cell.isSelected)
            XCTAssertTrue(String(describing: cell.value).contains(TestCopy.string("a11yPhotoKeyboardFocused")))
            XCTAssertEqual(cell.frame, origin)
            print("DS074 round \(generation) \(origin) -> \(cell.frame)")
        }
    }

    @MainActor
    func test_openingThumbnailPublishesTransitionEndpoints() {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        let ready = NSPredicate(format: "value CONTAINS %@", "source=true,destination=true,overlay=true,frame=true")
        expectation(for: ready, evaluatedWith: state)
        waitForExpectations(timeout: 5)
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 5))
        let reversed = NSPredicate(format: "value CONTAINS %@", "reverse=true")
        expectation(for: reversed, evaluatedWith: state)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func test_openingSelectedThumbnailWithReturnUsesSharedTransition() {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.click()
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS %@", "source=true,destination=true,overlay=true,frame=true"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
    }
}

final class InterruptedViewerUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"]
    }

    @MainActor
    func test_escapeDuringOpeningThenReturnDuringDismissal() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let origin = cell.frame
        let state = app.staticTexts["uiTestSharedTransitionState"]
        func awaitPhase(_ phase: String) {
            expectation(for: NSPredicate(format: "value CONTAINS %@", phase), evaluatedWith: state)
            waitForExpectations(timeout: 6)
            print("DS074 \(String(describing: state.value))")
        }
        cell.doubleClick()
        awaitPhase("returning=false,moving=true,pastHalf=true")
        captureDesignWindow("flight-forward")
        app.typeKey(.escape, modifierFlags: [])
        awaitPhase("returning=true,moving=true")
        captureDesignWindow("flight-reverse")
        app.typeKey(.return, modifierFlags: [])
        awaitPhase("generation=2,returning=false,moving=true")
        awaitPhase("pastHalf=true,visible=false,resumed=true")
        XCTAssertTrue(app.buttons["viewerToolbarBack"].exists)
        app.typeKey(.escape, modifierFlags: [])
        awaitPhase("source=false,destination=false")
        XCTAssertTrue(cell.isSelected)
        XCTAssertEqual(cell.frame.midX, origin.midX, accuracy: 1)
        XCTAssertEqual(cell.frame.midY, origin.midY, accuracy: 1)
        captureDesignWindow("flight-returned")
    }
}

final class MarkdownTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text = "# A document title long enough to wrap across multiple lines\n\n" +
            String(repeating: "A paragraph with enough content to make the page layout visible.\n\n", count: 35)
        return (Data(text.utf8), "md")
    }

    @MainActor
    func test_markdownUsesSharedTransitionInBothDirections() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS %@", "source=true,destination=true,overlay=true,frame=true"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        verifyDocumentReturn(name: "markdown", cell: cell)
    }
}

final class NarrowMarkdownTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { MarkdownTransitionUITest.uiTestImportPayload }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        MarkdownTransitionUITest.additionalLaunchArguments + ["-uitest-narrow-window", "1"]
    }

    @MainActor
    func test_narrowMarkdownKeepsPageLayout() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "markdown-narrow", cell: cell)
    }
}

final class LongMarkdownReadingUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { MarkdownTransitionUITest.additionalLaunchArguments }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text = (1...1200).map { "Paragraph \($0) · Reading across a long local document." }.joined(separator: "\n\n")
        return (Data(text.utf8), "md")
    }

    @MainActor
    func test_scrollAndReturnFromLongDocument() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "markdown-long", cell: cell)
    }
}

final class PDFTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 420, height: 620)
        guard let sink = CGDataConsumer(data: data),
              let pdf = CGContext(consumer: sink, mediaBox: &box, nil) else { return nil }
        for index in 0..<2 {
            pdf.beginPDFPage(nil)
            pdf.setFillColor(red: CGFloat(index), green: 0.3, blue: CGFloat(1 - index), alpha: 1)
            pdf.fill(box.insetBy(dx: 30, dy: 30))
            // Dense vector artwork with a distinct color on each page.
            pdf.setLineWidth(0.35)
            pdf.setStrokeColor(gray: 1, alpha: 0.4)
            for line in 0..<2400 {
                let y = CGFloat(line % 540) + 40
                pdf.move(to: CGPoint(x: 40, y: y))
                pdf.addCurve(to: CGPoint(x: 380, y: y), control1: CGPoint(x: 135, y: CGFloat(line % 310) + 30),
                             control2: CGPoint(x: 285, y: 570 - CGFloat(line % 265)))
                pdf.strokePath()
            }
            pdf.endPDFPage()
        }
        pdf.closePDF()
        return (data as Data, "pdf")
    }

    @MainActor
    func test_listPDFReturnsToOneCover() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let row = table.staticTexts.matching(identifier: "listFileSize").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.click()
        captureDesignWindow("paper-list")
        app.typeKey(.return, modifierFlags: [])
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false'"),
                    evaluatedWith: state)
        waitForExpectations(timeout: 9)
        app.typeKey(.escape, modifierFlags: [])
        expectation(for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"),
                    evaluatedWith: state)
        waitForExpectations(timeout: 5)
        captureDesignWindow("paper-list-closing")
        expectation(for: NSPredicate(format: "value CONTAINS 'source=false,destination=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 6)
        XCTAssertTrue(table.descendants(matching: .outlineRow).firstMatch.isSelected)
        captureDesignWindow("paper-list-returned")
    }

    @MainActor
    func test_reopenWhileSecondPageIsReturning() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        func waitForPhase(_ phase: String) {
            expectation(for: NSPredicate(format: "value CONTAINS %@", phase), evaluatedWith: state)
            waitForExpectations(timeout: 9)
        }
        cell.doubleClick()
        waitForPhase("painted=true")
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 3000)
        let second = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        waitForPhase("returning=true,moving=true")
        captureDesignWindow("paper-reversing")
        app.typeKey(.return, modifierFlags: [])
        waitForPhase("visible=true,resumed=true")
        captureDesignWindow("paper-resuming")
        waitForPhase("visible=false,resumed=true")
        XCTAssertTrue(second.exists)
        captureDesignWindow("paper-resumed")
        app.typeKey(.escape, modifierFlags: [])
        waitForPhase("source=false,destination=false")
        XCTAssertTrue(cell.isSelected)
    }

    @MainActor
    func test_scrolledPDFReturnsFromReader() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "pdf", cell: cell)
    }
}

private extension BaseUITestCase {
    @MainActor
    func verifyDocumentReturn(name: String, cell: XCUIElement) {
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'moving=true,pastHalf=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        captureDesignWindow(name + "-opening")
        expectation(for: NSPredicate(format: "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false' AND value CONTAINS 'frame=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 6)
        captureDesignWindow(name + "-landed")
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55))
            .scroll(byDeltaX: 0, deltaY: name == "markdown-long" ? 14000 : (name == "pdf" ? 3000 : 450))
        if name == "pdf" {
            XCTAssertTrue(app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(timeout: 4))
        }
        captureDesignWindow(name + "-scrolled")
        app.buttons["viewerToolbarBack"].click()
        expectation(for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        if name == "pdf" {
            XCTAssertTrue((state.value as? String)?.contains("pdfReuse=true") == true, String(describing: state.value))
        }
        captureDesignWindow(name + "-closing")
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "value CONTAINS 'source=false,destination=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)

        guard name == "pdf" || name == "markdown-long" else { return }
        // Resume in place without replaying the first-page cover. The
        // current viewport should still fly back on the second dismissal.
        cell.doubleClick()
        expectation(for: NSPredicate(format: "value CONTAINS 'destination=true' AND value CONTAINS 'painted=true' AND value CONTAINS 'visible=false' AND value CONTAINS 'frame=false'"),
                    evaluatedWith: state)
        waitForExpectations(timeout: 6)
        if name == "pdf" {
            XCTAssertTrue(app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(timeout: 4))
        }
        captureDesignWindow(name + "-reopened")
        app.buttons["viewerToolbarBack"].click()
        expectation(for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"),
                    evaluatedWith: state)
        waitForExpectations(timeout: 5)
        captureDesignWindow(name + "-second-return")
        expectation(for: NSPredicate(format: "value CONTAINS 'source=false,destination=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 6)
    }
}

final class ReducedMotionTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "YES"] }

    @MainActor
    func test_repeatedViewerAndPanelRoundTripsSkipFlight() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let origin = cell.frame
        let back = app.buttons["viewerToolbarBack"]
        let state = app.staticTexts["uiTestSharedTransitionState"]
        for _ in 0..<2 {
            cell.doubleClick()
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            XCTAssertTrue((state.value as? String)?.contains("overlay=false,frame=false,reverse=false") == true)
            back.click()
            XCTAssertTrue(cell.waitForExistence(timeout: 5))
            app.buttons["libraryToolbarFilter"].click()
            let close = app.buttons["libraryFilterClose"]
            XCTAssertTrue(close.waitForExistence(timeout: 3))
            close.click()
            XCTAssertTrue(close.waitForNonExistence(timeout: 3))
            XCTAssertEqual(cell.frame.midX, origin.midX, accuracy: 2)
            XCTAssertEqual(cell.frame.midY, origin.midY, accuracy: 2)
        }
    }
}

final class MarkdownInteractionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1", "-uitest-reduce-motion", "true"] }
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

        """ + (1...35).map { "\nSection \($0) — text for a reading position.\n" }.joined() +
            "\n## Results\n\n" + String(repeating: "The end of the document.\n\n", count: 15) + "End of notes"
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
        guard let line = sections.filter({ $0.exists && $0.isHittable }).min(by: {
            abs($0.frame.midY - middle) < abs($1.frame.midY - middle)
        }) else { return XCTFail("Expected a visible paragraph") }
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
        XCTAssertTrue(app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(timeout: 5))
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

private enum ReadingSample {
    @MainActor
    static let pdf = URL(fileURLWithPath: "/System/Library/ProductDocuments/ProductGuides/ENERGY STAR.pdf")
}

final class RealMarkdownReadingUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = Bundle(for: self).url(forResource: "feature-guide.md", withExtension: "txt") else { return nil }
        return (try? Data(contentsOf: url)).map { ($0, "md") }
    }
    @MainActor
    func test_featureGuide() throws {
        _ = try XCTUnwrap(Self.uiTestImportPayload)
        verifyReadingSample("md")
    }
}

final class RealPDFReadingUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        (try? Data(contentsOf: ReadingSample.pdf)).map { ($0, "pdf") }
    }
    @MainActor
    func test_systemGuide() throws {
        try XCTSkipUnless(Self.uiTestImportPayload != nil)
        verifyReadingSample("pdf")
    }
}

private extension BaseUITestCase {
    @MainActor
    func verifyReadingSample(_ name: String) {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let window = app.windows["ImageGallery.MainWindow"]
        let start = ContinuousClock.now
        cell.doubleClick()
        let state = app.staticTexts["uiTestSharedTransitionState"]
        let painted = NSPredicate(format: "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false'")
        let ready = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: painted, object: state)], timeout: 6) == .completed
        print("ReadingSample \(name) marker=\(ready) elapsed=\(start.duration(to: .now)) window=\(window.frame.size)")
        print("ReadingLanding \(name) \(state.value as? String ?? "")")
        captureDesignWindow("read-\(name)-default")
        XCTAssertTrue(ready)
        app.typeKey("+", modifierFlags: .command)
        captureDesignWindow("read-\(name)-zoom")
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 420)
        captureDesignWindow("read-\(name)-scroll")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }
}

final class MarkdownTypographyUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text = """
        # 城市漫步笔记

        初冬的下午，沿着河岸向西走。一路上的照片和录音按日期归档，便于日后对照同一地点在不同季节的变化。

        ## 河岸与旧车站

        > 雾散之后，旧站台的轮廓才从树影中显现出来。远处偶尔传来一两声汽笛。

        ### 归档顺序

        99. 检查照片的拍摄时间，将跨日的文件放到对应日期的文件夹中。
        100. 将录音与现场笔记放在一起。

        #### 文件名示例

        ```swift
        let location = "旧车站"
        let name = "2026-12-12_" + location
        ```

        - [x] 核对日期
        - [ ] 补充照片说明
        """
        return (Data(text.utf8), "md")
    }

    @MainActor
    func test_chineseReadingRhythm() {
        verifyReadingSample("typography")
    }
}

final class ZoomedMarkdownFlightUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { MarkdownTransitionUITest.additionalLaunchArguments }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { MarkdownInteractionUITest.uiTestImportPayload }

    @MainActor
    func test_zoomAndReturnFromWideTable() {
        verifyZoomedDocumentFlight("md")
    }
}

final class ZoomedPDFFlightUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { PDFTransitionUITest.additionalLaunchArguments }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }

    @MainActor
    func test_zoomAndReturnFromSecondPage() {
        verifyZoomedDocumentFlight("pdf")
    }
}

private extension BaseUITestCase {
    @MainActor
    func verifyZoomedDocumentFlight(_ kind: String) {
        let cell = firstPhotoCell()
        let state = app.staticTexts["uiTestSharedTransitionState"]
        func waitFor(_ parts: String...) {
            let conditions = parts.map { NSPredicate(format: "value CONTAINS %@", $0) }
            expectation(for: NSCompoundPredicate(andPredicateWithSubpredicates: conditions), evaluatedWith: state)
            waitForExpectations(timeout: 7)
        }
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        captureDesignWindow("flight-\(kind)-grid")
        cell.doubleClick()
        waitFor("moving=true,pastHalf=true", "sharp=true")
        captureDesignWindow("flight-\(kind)-opening")
        waitFor("painted=true", "visible=false")
        captureDesignWindow("flight-\(kind)-landed")
        app.typeKey("+", modifierFlags: .command)
        let window = app.windows["ImageGallery.MainWindow"]
        if kind == "pdf" {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)).scroll(byDeltaX: 0, deltaY: 3000)
            XCTAssertTrue(app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(timeout: 5))
        } else {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.45)).scroll(byDeltaX: 220, deltaY: 0)
        }
        captureDesignWindow("flight-\(kind)-zoom")
        app.buttons["viewerToolbarBack"].click()
        waitFor("returning=true,moving=true", "captured=true")
        captureDesignWindow("flight-\(kind)-closing")
        waitFor("source=false,destination=false")
        XCTAssertTrue(cell.isSelected)
        captureDesignWindow("flight-\(kind)-returned")
    }
}
