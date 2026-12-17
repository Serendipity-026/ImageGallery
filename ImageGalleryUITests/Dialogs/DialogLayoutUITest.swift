import XCTest

final class DialogLayoutUITest: BaseUITestCase {
    override class var additionalLaunchArguments: [String] { ["-uitest-dialog-layout"] }

    func test_longActionsStackAndRemainAvailable() {
        let cancel = app.buttons["layoutFixtureCancel"]
        let proceed = app.buttons["layoutFixtureContinue"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(proceed.exists)
        XCTAssertTrue(cancel.isHittable)
        XCTAssertTrue(proceed.isHittable)
        XCTAssertGreaterThan(proceed.frame.minY, cancel.frame.maxY)
        let center = app.windows["ImageGallery.MainWindow"].frame.midX
        XCTAssertEqual(cancel.frame.midX, center, accuracy: 2)
        XCTAssertEqual(proceed.frame.midX, center, accuracy: 2)
        XCTAssertGreaterThan(cancel.frame.width, 200)
        XCTAssertGreaterThan(proceed.frame.width, 200)
        captureDesignWindow("long")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
    }
}

final class FormDialogLayoutUITest: BaseUITestCase {
    override class var additionalLaunchArguments: [String] { ["-uitest-form-dialog-layout"] }

    func test_longActionsStackAndStayAvailableWhileScrolling() {
        let cancel = app.buttons["layoutFixtureCancel"]
        let proceed = app.buttons["layoutFixtureContinue"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(proceed.isHittable)
        XCTAssertTrue(cancel.isHittable)
        XCTAssertGreaterThan(proceed.frame.minY, cancel.frame.maxY)
        let center = app.windows["ImageGallery.MainWindow"].frame.midX
        XCTAssertEqual(cancel.frame.midX, center, accuracy: 2)
        XCTAssertEqual(proceed.frame.midX, center, accuracy: 2)
        let initialFrame = proceed.frame
        captureDesignWindow("scroll")
        app.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: -250)
        XCTAssertTrue(proceed.isHittable)
        XCTAssertEqual(proceed.frame.minY, initialFrame.minY, accuracy: 1)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
    }
}
