import XCTest

final class ReadingStressUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (Data("fixture".utf8), "md") }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-large-documents", "YES", "-uitest-reduce-motion", "false"] }

    @MainActor
    private func sample(_ stage: String) {
        let center = DistributedNotificationCenter.default()
        let response = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.Memory.\(mediaFixtureToken)"),
                                                    object: nil, notificationCenter: center)
        response.handler = { notification in
            guard let value = notification.object as? String else { return false }
            print("ReadingMemory \(stage) \(value)")
            return true
        }
        center.postNotificationName(Notification.Name("ImageGallery.UITest.ReadMemory"), object: mediaFixtureToken,
                                    userInfo: nil, deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [response], timeout: 3), .completed)
    }

    @MainActor
    func test_repeatedReading() {
        let cell = app.groups.matching(NSPredicate(format: "label == 'book.pdf'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 25))
        let page = app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 512, 512)]
        let end = app.staticTexts["长文结尾"]
        sample("grid")
        cell.doubleClick()
        XCTAssertTrue(app.descendants(matching: .any)[TestCopy.format("a11yViewerPDFPagePosition", 1, 512)].waitForExistence(timeout: 10))
        app.typeKey(.end, modifierFlags: [])
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        captureDesignWindow("stress-scan")
        sample("scan")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["长文开头"].waitForExistence(timeout: 15))
        app.typeKey(.end, modifierFlags: [])
        captureDesignWindow("stress-end")
        XCTAssertTrue(end.waitForExistence(timeout: 10))
        XCTAssertTrue(end.isHittable)
        sample("markdown")
        app.typeKey(.home, modifierFlags: [])
        let link = app.staticTexts["跳到中段"]
        XCTAssertTrue(link.waitForExistence(timeout: 6))
        link.click()
        XCTAssertTrue(app.staticTexts["Middle"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Middle"].isHittable)
        app.typeKey(.end, modifierFlags: [])
        XCTAssertTrue(end.waitForExistence(timeout: 6))
        for round in 1...16 {
            app.typeKey(.leftArrow, modifierFlags: [])
            XCTAssertTrue(page.waitForExistence(timeout: 8))
            sample("pdf-\(round)")
            app.typeKey(.rightArrow, modifierFlags: [])
            XCTAssertTrue(end.waitForExistence(timeout: 8))
            XCTAssertTrue(end.isHittable)
            sample("md-\(round)")
        }
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(page.waitForExistence(timeout: 8))
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 8))
        XCTAssertTrue(cell.isSelected)
        sample("return")
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        sample("idle")
    }
}
