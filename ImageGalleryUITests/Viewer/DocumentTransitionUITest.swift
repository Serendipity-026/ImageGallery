import XCTest

final class MarkdownTransitionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"]
    }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text =
            "# A document title long enough to wrap across multiple lines\n\n"
            + String(repeating: "A paragraph with enough content to make the page layout visible.\n\n", count: 35)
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
        expectation(
            for: NSPredicate(format: "value CONTAINS %@", "source=true,destination=true,overlay=true,frame=true"),
            evaluatedWith: state)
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
        let text = (1...1200).map { "Paragraph \($0) · Reading across a long local document." }.joined(
            separator: "\n\n")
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
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", "false", "-uitest-slow-viewer-flight", "YES"]
    }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 420, height: 620)
        guard let sink = CGDataConsumer(data: data),
            let pdf = CGContext(consumer: sink, mediaBox: &box, nil)
        else { return nil }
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
                pdf.addCurve(
                    to: CGPoint(x: 380, y: y), control1: CGPoint(x: 135, y: CGFloat(line % 310) + 30),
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
        expectation(
            for: NSPredicate(format: "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false'"),
            evaluatedWith: state)
        waitForExpectations(timeout: 9)
        app.typeKey(.escape, modifierFlags: [])
        expectation(
            for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"),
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

extension BaseUITestCase {
    @MainActor
    fileprivate func verifyDocumentReturn(name: String, cell: XCUIElement) {
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'moving=true,pastHalf=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        captureDesignWindow(name + "-opening")
        expectation(
            for: NSPredicate(
                format:
                    "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false' AND value CONTAINS 'frame=true'"),
            evaluatedWith: state)
        waitForExpectations(timeout: 6)
        captureDesignWindow(name + "-landed")
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55))
            .scroll(byDeltaX: 0, deltaY: name == "markdown-long" ? 14000 : (name == "pdf" ? 3000 : 450))
        if name == "pdf" {
            XCTAssertTrue(
                app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(
                    timeout: 4))
        }
        captureDesignWindow(name + "-scrolled")
        app.buttons["viewerToolbarBack"].click()
        expectation(
            for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"),
            evaluatedWith: state)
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
        expectation(
            for: NSPredicate(
                format:
                    "value CONTAINS 'destination=true' AND value CONTAINS 'painted=true' AND value CONTAINS 'visible=false' AND value CONTAINS 'frame=false'"
            ),
            evaluatedWith: state)
        waitForExpectations(timeout: 6)
        if name == "pdf" {
            XCTAssertTrue(
                app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(
                    timeout: 4))
        }
        captureDesignWindow(name + "-reopened")
        app.buttons["viewerToolbarBack"].click()
        expectation(
            for: NSPredicate(format: "value CONTAINS 'returning=true,moving=true' AND value CONTAINS 'captured=true'"),
            evaluatedWith: state)
        waitForExpectations(timeout: 5)
        captureDesignWindow(name + "-second-return")
        expectation(for: NSPredicate(format: "value CONTAINS 'source=false,destination=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 6)
    }
}
