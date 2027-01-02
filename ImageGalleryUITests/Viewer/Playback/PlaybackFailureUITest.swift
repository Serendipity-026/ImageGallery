import AppKit
import XCTest

class UnavailableVideoUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
            let data = try? Data(contentsOf: url)
        else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func verifyFailureAndRetry() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(app.buttons["mediaPlaybackToggle"].isEnabled)
        let retry = app.buttons[TestCopy.string("immersiveRetry")]
        XCTAssertTrue(retry.exists)
        XCTAssertTrue(app.buttons[TestCopy.string("openInDefaultApp")].exists)
        retry.click()
        XCTAssertTrue(failure.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["mediaPlaybackToggle"].isEnabled)
    }
}

final class MissingVideoUITest: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "missing"] }
    @MainActor
    func test_missingVideoShowsRecoverableError() { verifyFailureAndRetry() }
}

final class CorruptVideoUITest: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "corrupt"] }
    @MainActor
    func test_corruptVideoShowsRecoverableError() { verifyFailureAndRetry() }
}

class InterruptedMediaUITestBase: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "interruptible"] }

    @MainActor
    private func verifyRecoveredClockAdvances() {
        // A pause-label check can already consume the first second. Poll the
        // elapsed component only, allowing XCTest to miss the 00:01 tick.
        let clock = app.staticTexts["mediaPlaybackTime"]
        let advanced = NSPredicate { element, _ in
            guard let text = (element as? XCUIElement)?.value as? String,
                let elapsed = text.components(separatedBy: " / ").first
            else { return false }
            return elapsed.split(separator: ":").contains { (Int($0) ?? 0) > 0 }
        }
        expectation(for: advanced, evaluatedWith: clock)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    func verifyAtomicReplacementAndRetry() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let replaced = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.MediaReplaced"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.ReplaceMedia"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        XCTAssertEqual(
            XCTWaiter.wait(for: [replaced], timeout: 5), .completed,
            "Replacement must preserve size and timestamp while changing file identity")
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8))
        XCTAssertFalse(toggle.isEnabled)
        app.buttons[TestCopy.string("immersiveRetry")].click()
        let retried = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [retried], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        toggle.click()
        verifyRecoveredClockAdvances()
    }

    @MainActor
    func verifyInterruptionAndRecovery() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let interrupted = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.MediaInterrupted"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InterruptMedia"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        XCTAssertEqual(
            XCTWaiter.wait(for: [interrupted], timeout: 5), .completed, "The isolated fixture must actually be removed")
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(
            failure.waitForExistence(timeout: 8), "Removing the active file should stop playback and show recovery")
        XCTAssertFalse(toggle.isEnabled)
        let restored = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.MediaRestored"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.RestoreMedia"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        XCTAssertEqual(
            XCTWaiter.wait(for: [restored], timeout: 5), .completed,
            "The isolated fixture must be restored before retry")
        app.buttons[TestCopy.string("immersiveRetry")].click()
        let retried = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(
            XCTWaiter.wait(for: [retried], timeout: 10), .completed, "Restored media should be playable after retry")
        XCTAssertFalse(failure.exists)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        verifyRecoveredClockAdvances()
    }

    @MainActor
    func verifyTruncatedMediaStopsAndRecovers() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let corrupted = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.MediaCorrupted"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.CorruptMedia"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        XCTAssertEqual(
            XCTWaiter.wait(for: [corrupted], timeout: 5), .completed, "The existing fixture must actually be truncated")
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8), "An in-place change to the playing file must stop playback")
        XCTAssertFalse(toggle.isEnabled)
        let restored = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.MediaRestored"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.RestoreMedia"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed)
        app.buttons[TestCopy.string("immersiveRetry")].click()
        let retryReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [retryReady], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        toggle.click()
        verifyRecoveredClockAdvances()
    }
}

final class InterruptedVideoUITest: InterruptedMediaUITestBase, @unchecked Sendable {
    @MainActor
    func test_replacedVideoStopsAndRetryRecovers() { verifyAtomicReplacementAndRetry() }
    @MainActor
    func test_removedVideoStopsAndRetryRecovers() { verifyInterruptionAndRecovery() }

    @MainActor
    func test_truncatedPlayingVideoStopsAndRecovers() { verifyTruncatedMediaStopsAndRecovers() }

}

final class InterruptedAudioUITest: InterruptedMediaUITestBase, @unchecked Sendable {
    @MainActor
    func test_replacedAudioStopsAndRetryRecovers() { verifyAtomicReplacementAndRetry() }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
            let data = try? Data(contentsOf: url)
        else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_removedAudioStopsAndRetryRecovers() { verifyInterruptionAndRecovery() }
    @MainActor
    func test_truncatedPlayingAudioStopsAndRecovers() { verifyTruncatedMediaStopsAndRecovers() }
}
