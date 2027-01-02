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
            expectation(
                for: NSPredicate(
                    format:
                        "value CONTAINS 'source=false,destination=false' AND value CONTAINS 'reverse=true' AND value CONTAINS 'visible=false'"
                ), evaluatedWith: state)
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
        expectation(
            for: NSPredicate(format: "value CONTAINS %@", "source=true,destination=true,overlay=true,frame=true"),
            evaluatedWith: state)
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

extension BaseUITestCase {
    @MainActor
    fileprivate func verifyZoomedDocumentFlight(_ kind: String) {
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
            XCTAssertTrue(
                app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 2, 2)].waitForExistence(
                    timeout: 5))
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
