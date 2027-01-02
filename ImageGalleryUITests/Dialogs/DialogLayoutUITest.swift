import XCTest

final class DialogLayoutUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-dialog-layout", "-uitest-narrow-window", "-uitest-appearance", "light"] }

    @MainActor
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
        assertDialogBounds(proceed)
        captureDesignWindow("long")
        let scroll = app.scrollViews["dialogMessageScroll"]
        XCTAssertTrue(scroll.exists)
        let initial = proceed.frame
        let message = scroll.staticTexts.firstMatch
        let start = message.frame
        scroll.scroll(byDeltaX: 0, deltaY: 900)
        print("DS-03.4 message", start, message.frame, scroll.frame)
        XCTAssertLessThan(message.frame.minY, start.minY)
        XCTAssertLessThanOrEqual(message.frame.maxY, scroll.frame.maxY + 1)
        XCTAssertEqual(proceed.frame, initial)
        XCTAssertTrue(proceed.isHittable)
        captureDesignWindow("long-end")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
    }
}

final class FormDialogLayoutUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-form-dialog-layout", "-uitest-narrow-window", "-uitest-appearance", "light"] }

    @MainActor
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
        assertDialogBounds(proceed)
        let scroll = app.scrollViews["dialogFormScroll"]
        scroll.scroll(byDeltaX: 0, deltaY: 900)
        captureDesignWindow("scroll-end")
        XCTAssertTrue(scroll.frame.contains(scroll.staticTexts["Form row 19"].frame))
        XCTAssertTrue(proceed.isHittable)
        XCTAssertEqual(proceed.frame.minY, initialFrame.minY, accuracy: 1)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
    }
}

extension BaseUITestCase {
    @MainActor
    func assertDialogBounds(_ action: XCUIElement, line: UInt = #line) {
        let window = app.windows["ImageGallery.MainWindow"].frame
        let sheet = app.sheets.firstMatch.frame
        print("DS-03.4", window, sheet, action.frame)
        XCTAssertLessThanOrEqual(window.height, 500, line: line)
        XCTAssertLessThanOrEqual(sheet.height, 420, line: line)
        XCTAssertTrue(window.contains(sheet), line: line)
        XCTAssertTrue(sheet.contains(action.frame), line: line)
        let cancel = app.sheets.firstMatch.buttons[TestCopy.string("cancel")]
        if cancel.exists {
            XCTAssertEqual(cancel.frame.union(action.frame).midX, sheet.midX, accuracy: 1, line: line)
            XCTAssertEqual(cancel.frame.midY, action.frame.midY, accuracy: 1, line: line)
        }
        XCTAssertEqual(sheet.maxY - action.frame.maxY, 12, accuracy: 1, line: line)
    }
}
