import AppKit
import XCTest

class MediaPlaybackUITestBase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func verifyInspectorNoteKeyboardIsolation() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        app.typeKey("i", modifierFlags: [])
        let note = app.textFields["photoInfoNoteEditor"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        note.click()
        note.typeText("audio video jklm[]")
        XCTAssertEqual(note.value as? String, "audio video jklm[]")
        XCTAssertEqual(
            toggle.label, TestCopy.string("mediaPlaybackPlay"), "Typing a space in the note must not start playback")
        app.buttons["photoInfoInspectorClose"].click()
        app.typeKey(.space, modifierFlags: [])
        let playing = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        toggle.click()
        app.typeKey("i", modifierFlags: [])
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertEqual(note.value as? String, "audio video jklm[]", "Closing the inspector must preserve the note")
    }

    @MainActor
    func verifyPlayerFailureAndRetry() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"), object: mediaFixtureToken, userInfo: nil,
            deliverImmediately: true)
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8))
        XCTAssertFalse(toggle.isEnabled)
        XCTAssertLessThanOrEqual(failure.frame.width, 521, "The recovery panel should keep its readable width")
        captureDesignWindow("playback-retry")
        app.buttons[TestCopy.string("immersiveRetry")].click()
        let retried = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [retried], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        toggle.click()
        let time = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "00:01"), evaluatedWith: time)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func verifyPausedSeeking() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        let progress = app.sliders["mediaPlaybackPosition"]
        let time = app.staticTexts["mediaPlaybackTime"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        progress.adjust(toNormalizedSliderPosition: 0.5)
        let positioned = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value MATCHES %@", "00:0[6-9] / .*"), object: time)
        XCTAssertEqual(XCTWaiter.wait(for: [positioned], timeout: 8), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        let pausedTime = time.value as? String ?? ""
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
                (time.value as? String ?? "") != pausedTime
            }, object: nil)
        changed.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 1.5), .completed)
        toggle.click()
        let advancing = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
                (time.value as? String ?? "") != pausedTime
            }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
    }

    @MainActor
    func verifyProgressAccessibility() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let initial = slider.label
        XCTAssertTrue(
            initial.hasPrefix("\(TestCopy.string("mediaPlaybackPosition")), 00:00 / 00:1"),
            "Slider should describe elapsed and total time: \(initial)")
        slider.adjust(toNormalizedSliderPosition: 0.7)
        let displayed = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value MATCHES %@", "00:1[0-1] / .*"), evaluatedWith: displayed)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(slider.label.contains(" / 00:1"))
    }

    @MainActor
    func verifySeekingWhilePlaying() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(progress.isEnabled)
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).click()
        let position = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value MATCHES %@", "00:0[6-9] / .*"), evaluatedWith: position)
        waitForExpectations(timeout: 6)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"), "Seeking must preserve the playing state")
        expectation(for: NSPredicate(format: "value MATCHES %@", "00:(0[7-9]|1[0-2]) / .*"), evaluatedWith: position)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func verifyKeyboardAndReplay() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        app.typeKey(.space, modifierFlags: [])
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        app.typeKey(.space, modifierFlags: [])
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let position = app.staticTexts["mediaPlaybackTime"]
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.adjust(toNormalizedSliderPosition: 0.9)
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "00:1"), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 8)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let replayPosition = position.value as? String ?? ""
        let seconds =
            Int(replayPosition.split(separator: ":").dropFirst().first?.split(separator: " ").first ?? "") ?? -1
        XCTAssertTrue((0...5).contains(seconds), "Replay must restart near zero: \(replayPosition)")
        expectation(for: NSPredicate(format: "value MATCHES %@", "00:0[1-5] / .*"), evaluatedWith: position)
        waitForExpectations(timeout: 6)
    }

    @MainActor
    func verifyPlayback() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let canvas = app.descendants(matching: .any)["mediaPlaybackCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let toggle = app.buttons["mediaPlaybackToggle"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed, app.debugDescription)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        let position = app.staticTexts["mediaPlaybackTime"]
        XCTAssertTrue(position.waitForExistence(timeout: 3))
        let initialTime = position.value as? String ?? position.label
        let initialFrame = position.frame
        let playCenter = toggle.frame.midX
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        expectation(for: NSPredicate(format: "value != %@", initialTime), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(progress.isEnabled)
        let pausedTime = position.value as? String ?? ""
        XCTAssertEqual(position.frame.width, initialFrame.width, accuracy: 0.5)
        XCTAssertEqual(position.frame.maxX, initialFrame.maxX, accuracy: 0.5)
        XCTAssertEqual(toggle.frame.midX, playCenter, accuracy: 0.5)
        captureDesignWindow("numeric-playback")
        progress.adjust(toNormalizedSliderPosition: 0.7)
        expectation(for: NSPredicate(format: "value != %@", pausedTime), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"), "Seeking must preserve the paused state")
        let mute = app.buttons["mediaPlaybackMute"]
        XCTAssertTrue(mute.exists)
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackMute"))
        let seekTime = position.value as? String ?? ""
        let seekSeconds = Int(seekTime.split(separator: ":").dropFirst().first?.split(separator: " ").first ?? "") ?? -1
        XCTAssertGreaterThan(
            seekSeconds, 5, "Seek position should persist after the player reports its actual time: \(seekTime)")
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(canvas.waitForNonExistence(timeout: 5))
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let reopened = app.buttons["mediaPlaybackToggle"]
        let reopenedReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == true"), object: reopened)
        XCTAssertEqual(XCTWaiter.wait(for: [reopenedReady], timeout: 10), .completed)
        XCTAssertEqual(reopened.label, TestCopy.string("mediaPlaybackPlay"), "Reopening should start paused")
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00"))
    }
}
