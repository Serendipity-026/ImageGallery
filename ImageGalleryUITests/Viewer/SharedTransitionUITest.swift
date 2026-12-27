import XCTest

final class SharedTransitionUITest: BaseUITestCase {
    override class var uiTestImportFixtureCount: Int { 3 }
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }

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
        XCTAssertTrue(String(describing: second.value).contains("键盘焦点"))
        XCTAssertEqual(second.frame, origin)
        let state = app.staticTexts["uiTestSharedTransitionState"]
        XCTAssertTrue((state.value as? String)?.contains("source=false,destination=false") == true)
    }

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
            XCTAssertTrue(String(describing: cell.value).contains("键盘焦点"))
            XCTAssertEqual(cell.frame, origin)
            print("DS074 round \(generation) \(origin) -> \(cell.frame)")
        }
    }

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

final class InterruptedViewerUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"]
    }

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

final class MarkdownTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"] }
    override class var uiTestImportPayload: (Data, String)? {
        let text = "# A document title long enough to wrap across multiple lines\n\n" +
            String(repeating: "A paragraph with enough content to make the page layout visible.\n\n", count: 35)
        return (Data(text.utf8), "md")
    }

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

final class NarrowMarkdownTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportPayload: (Data, String)? { MarkdownTransitionUITest.uiTestImportPayload }
    override class var additionalLaunchArguments: [String] {
        MarkdownTransitionUITest.additionalLaunchArguments + ["-uitest-narrow-window", "1"]
    }

    func test_narrowMarkdownKeepsPageLayout() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "markdown-narrow", cell: cell)
    }
}

final class LongMarkdownReadingUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { MarkdownTransitionUITest.additionalLaunchArguments }
    override class var uiTestImportPayload: (Data, String)? {
        let text = (1...1200).map { "Paragraph \($0) · Reading across a long local document." }.joined(separator: "\n\n")
        return (Data(text.utf8), "md")
    }

    func test_scrollAndReturnFromLongDocument() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "markdown-long", cell: cell)
    }
}

final class PDFTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"] }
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

    func test_scrolledPDFReturnsFromReader() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        verifyDocumentReturn(name: "pdf", cell: cell)
    }
}

private extension BaseUITestCase {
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
            XCTAssertTrue(app.descendants(matching: .any)["第 2 页，共 2 页"].waitForExistence(timeout: 4))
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
    }
}

final class ReducedMotionTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "YES"] }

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

final class MarkdownInteractionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1", "-uitest-reduce-motion", "true"] }
    override class var uiTestImportPayload: (Data, String)? {
        let text = """
        # Reading notes

        [Jump to results](#results) · [Documentation](https://example.org)

        ```swift
        let documents = library.files.filter { $0.isReadable && $0.lastOpened != nil }
        print(documents.count)
        ```

        | File name | Format | Revision | Last opened | Location | Status |
        | :--- | :--- | ---: | :--- | :--- | :--- |
        | Field notes | Markdown | 12 | December 18 | Archive | Ready |
        | Contact sheet | PDF | 8 | December 21 | Library | Ready |

        """ + (1...35).map { "\nSection \($0) — text for a reading position.\n" }.joined() +
            "\n## Results\n\n" + String(repeating: "The end of the document.\n\n", count: 15)
        return (Data(text.utf8), "md")
    }

    func test_codeSelectionAndLocalLink() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let title = app.staticTexts["Reading notes"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(app.buttons["复制代码"].waitForExistence(timeout: 3))
        let code = window.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.55))
        code.doubleClick()
        captureDesignWindow("markdown-selected")
        code.rightClick()
        XCTAssertTrue(app.menuItems["拷贝"].firstMatch.isEnabled)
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

final class PDFInteractionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "true"] }
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }

    func test_resumeSecondPage() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        app.typeKey("+", modifierFlags: .command)
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 3000)
        let second = app.descendants(matching: .any)["第 2 页，共 2 页"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        captureDesignWindow("pdf-before")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        captureDesignWindow("pdf-resume")
    }
}
