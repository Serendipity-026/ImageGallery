import AppKit
import XCTest

class AsyncFeedbackCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

    @MainActor
    class var reduced: Bool { false }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", reduced ? "YES" : "NO", "-uitest-delay-media-load", "1"]
    }
    @MainActor
    var prefix: String { type(of: self).reduced ? "async-reduced-" : "async-normal-" }

    @MainActor
    func checkRetry() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        let loading = app.descendants(matching: .any)["mediaPlaybackLoading"]
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        let retry = app.buttons[TestCopy.string("immersiveRetry")]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        let origin = toggle.frame
        XCTAssertFalse(loading.exists)
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"),
            object: mediaFixtureToken, userInfo: nil, deliverImmediately: true
        )
        XCTAssertTrue(failure.waitForExistence(timeout: 5))
        XCTAssertFalse(toggle.isEnabled)
        XCTAssertFalse(loading.exists)
        captureDesignWindow(prefix + "error")
        retry.click()
        XCTAssertTrue(loading.exists)
        XCTAssertFalse(retry.exists)
        XCTAssertFalse(toggle.isEnabled)
        captureDesignWindow(prefix + "loading")
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCTAssertFalse(loading.exists)
        XCTAssertFalse(failure.exists)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertEqual(toggle.frame, origin)
        captureDesignWindow(prefix + "ready")
    }

    @MainActor
    func checkMessages() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        for attempt in 0...1 {
            cell.click()
            app.typeKey(.delete, modifierFlags: [])
            let confirm = try XCTUnwrap(destructiveConfirmButton(identifier: "confirmRecycleDelete", titles: [TestCopy.string("toolbarMoveToRecycleBin")]))
            if attempt == 0 {
                captureDesignWindow(prefix + "dialog")
                app.typeKey(.escape, modifierFlags: [])
                XCTAssertTrue(confirm.waitForNonExistence(timeout: 3))
                XCTAssertTrue(cell.exists)
            } else {
                confirm.click()
                XCTAssertTrue(cell.waitForNonExistence(timeout: 4))
            }
        }
        let messages = app.buttons["importMessagesButton"]
        let undo = app.buttons["toastUndoAction"]
        let panel = app.descendants(matching: .any)["messageCenterSurface"]
        messages.click()
        XCTAssertTrue(undo.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        messages.click()
        XCTAssertTrue(undo.waitForExistence(timeout: 4))
        let attachment = XCTAttachment(screenshot: panel.screenshot())
        attachment.name = "design-" + prefix + "messages"
        attachment.lifetime = .keepAlways
        add(attachment)
        undo.click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        XCTAssertTrue(undo.waitForNonExistence(timeout: 3))
        XCTAssertEqual(photoCellCount(), 1)
    }
}

final class AsyncFeedbackUITest: AsyncFeedbackCase, @unchecked Sendable {
    @MainActor
    func test_retry() { checkRetry() }
    @MainActor
    func test_messages() throws { try checkMessages() }
}

final class ReducedAsyncFeedbackUITest: AsyncFeedbackCase, @unchecked Sendable {
    @MainActor
    override class var reduced: Bool { true }
    @MainActor
    func test_retry() { checkRetry() }
    @MainActor
    func test_messages() throws { try checkMessages() }
}
