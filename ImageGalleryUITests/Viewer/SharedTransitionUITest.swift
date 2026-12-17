import XCTest

final class SharedTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }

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

final class MarkdownTransitionUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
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
        back.click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "value CONTAINS %@", "reverse=true"), evaluatedWith: state)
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
