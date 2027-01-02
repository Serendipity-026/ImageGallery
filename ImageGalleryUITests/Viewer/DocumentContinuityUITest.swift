import XCTest

final class DocumentContinuityUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? { MarkdownInteractionUITest.uiTestImportPayload }
    @MainActor
    override class var additionalLaunchArguments: [String] { MarkdownTransitionUITest.additionalLaunchArguments }

    @MainActor
    func test_interruptFlightThenAlternateReaders() {
        let cell = app.groups.matching(NSPredicate(format: "label == 'import-fixture.pdf'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'moving=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        app.typeKey(.rightArrow, modifierFlags: [])
        let heading = app.staticTexts["Reading notes"]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertTrue((state.value as? String)?.contains("visible=false") == true)
        captureDesignWindow("markdown-interrupted")
        app.links["#results"].click()
        let results = app.staticTexts["Results"]
        XCTAssertTrue(results.waitForExistence(timeout: 4))
        app.typeKey(.leftArrow, modifierFlags: [])
        let first = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 1, 2)]
        let second = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)]
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 3000)
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            app.typeKey(.rightArrow, modifierFlags: [])
            XCTAssertTrue(results.waitForExistence(timeout: 4))
            XCTAssertTrue(results.isHittable)
            XCTAssertFalse(second.exists)
            app.typeKey(.leftArrow, modifierFlags: [])
            XCTAssertTrue(second.waitForExistence(timeout: 4))
            XCTAssertFalse(results.exists)
        }
        captureDesignWindow("pdf-alternated")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(cell.isSelected)
    }
}

final class TallMarkdownBlockUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1", "-uitest-reduce-motion", "false"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let lines = (1...500).map { "line \($0)    sample" }.joined(separator: "\n")
        return (Data(("```text\n" + lines + "\n```").utf8), "md")
    }

    @MainActor
    func test_reopenInsideSingleFence() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let code = app.staticTexts["TEXT"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        let bar = app.scrollViews.firstMatch.scrollBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 4))
        let window = app.windows["ImageGallery.MainWindow"]
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).scroll(byDeltaX: 0, deltaY: 3000)
        let before = Double(String(describing: bar.value ?? "")) ?? 0
        XCTAssertGreaterThan(before, 0.1)
        captureDesignWindow("markdown-fence-before")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        captureDesignWindow("markdown-fence-after")
        XCTAssertEqual(Double(String(describing: bar.value ?? "")) ?? 0, before, accuracy: 0.005)
    }
}

final class EmptyDocumentUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? { (Data(" \n\t\n".utf8), "md") }

    @MainActor
    func test_blankMarkdownRemainsNavigable() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let first = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 1, 2)]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyDocument")].waitForExistence(timeout: 5))
        XCTAssertFalse(first.exists)
        captureDesignWindow("markdown-empty")
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }
}

final class UnreadablePDFUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { PDFTransitionUITest.uiTestImportPayload }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "corrupt"] }

    @MainActor
    func test_canReturnFromUnreadablePDF() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        XCTAssertTrue(app.staticTexts[TestCopy.string("unreadablePDF")].waitForExistence(timeout: 5))
        captureDesignWindow("pdf-unreadable")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }
}

final class MissingMarkdownUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (Data("# Original".utf8), "md") }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "missing"] }

    @MainActor
    func test_missingFileCanReturnToLibrary() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let failure = app.staticTexts.matching(
            NSPredicate(format: "value BEGINSWITH %@", TestCopy.string("detailLoadFailed"))
        ).firstMatch
        XCTAssertTrue(failure.waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["Original"].exists)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cell.waitForExistence(timeout: 6))
        XCTAssertTrue(cell.isSelected)
    }
}
