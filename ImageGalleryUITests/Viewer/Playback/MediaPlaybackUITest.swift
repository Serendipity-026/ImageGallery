import XCTest
import AppKit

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
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"), "Typing a space in the note must not start playback")
        app.buttons["photoInfoInspectorClose"].click()
        app.typeKey(.space, modifierFlags: [])
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), object: toggle)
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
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
        let positioned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value MATCHES %@", "00:0[6-9] / .*"), object: time)
        XCTAssertEqual(XCTWaiter.wait(for: [positioned], timeout: 8), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        let pausedTime = time.value as? String ?? ""
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (time.value as? String ?? "") != pausedTime
        }, object: nil)
        changed.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 1.5), .completed)
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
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
        XCTAssertTrue(initial.hasPrefix("\(TestCopy.string("mediaPlaybackPosition")), 00:00 / 00:1"), "Slider should describe elapsed and total time: \(initial)")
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        app.typeKey(.space, modifierFlags: [])
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let position = app.staticTexts["mediaPlaybackTime"]
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.adjust(toNormalizedSliderPosition: 0.9)
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "00:1"), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 8)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let replayPosition = position.value as? String ?? ""
        let seconds = Int(replayPosition.split(separator: ":").dropFirst().first?.split(separator: " ").first ?? "") ?? -1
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        expectation(for: NSPredicate(format: "value != %@", initialTime), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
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
        XCTAssertGreaterThan(seekSeconds, 5, "Seek position should persist after the player reports its actual time: \(seekTime)")
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(canvas.waitForNonExistence(timeout: 5))
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.doubleClick()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let reopened = app.buttons["mediaPlaybackToggle"]
        let reopenedReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: reopened)
        XCTAssertEqual(XCTWaiter.wait(for: [reopenedReady], timeout: 10), .completed)
        XCTAssertEqual(reopened.label, TestCopy.string("mediaPlaybackPlay"), "Reopening should start paused")
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00"))
    }
}

final class VideoPlaybackUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_videoOpensAndPlaysInViewer() { verifyPlayback() }
    @MainActor
    func test_videoKeyboardAndReplay() { verifyKeyboardAndReplay() }
    @MainActor
    func test_videoSeekWhilePlaying() { verifySeekingWhilePlaying() }
    @MainActor
    func test_videoSeekWhilePaused() { verifyPausedSeeking() }
    @MainActor
    func test_videoPlaybackFailureAndRetry() { verifyPlayerFailureAndRetry() }
    @MainActor
    func test_videoInspectorNoteDoesNotStartPlayback() { verifyInspectorNoteKeyboardIsolation() }
    @MainActor
    func test_progressPointerClickSeeks() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackPosition"]
        let time = app.staticTexts["mediaPlaybackTime"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let positioned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value MATCHES %@", "00:0[6-8] / .*"), object: time)
        XCTAssertEqual(XCTWaiter.wait(for: [positioned], timeout: 5), .completed, "Pointer click did not seek: \(time.value ?? "missing")")
    }
    @MainActor
    func test_progressSliderArrowKeysSeek() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        guard let before = slider.value as? NSNumber else { XCTFail("Expected numeric slider value"); return }
        app.typeKey(.leftArrow, modifierFlags: [])
        expectation(for: NSPredicate(format: "value < %@", before), evaluatedWith: slider)
        waitForExpectations(timeout: 5)
        let position = app.staticTexts["mediaPlaybackTime"]
        let expectedSeconds = max(0, Int(before.doubleValue - 1))
        let expectedTime = String(format: "00:%02d /", expectedSeconds)
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", expectedTime), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        captureDesignWindow("slider-position")
        app.typeKey(.home, modifierFlags: [])
        expectation(for: NSPredicate(format: "value == 0"), evaluatedWith: slider)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func test_progressAccessibilityExposesTimeAndRemainsAdjustable() { verifyProgressAccessibility() }

    @MainActor
    func test_inspectorTogglesKeepVideoPlayingAndResizeCanvas() {
        startPlayback()
        let canvas = app.descendants(matching: .any)["mediaPlaybackCanvas"]
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        let toggle = app.buttons["mediaPlaybackToggle"]
        let time = app.staticTexts["mediaPlaybackTime"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        let initialWidth = canvas.frame.width
        let initialTime = time.value as? String ?? ""

        for _ in 0..<2 {
            app.typeKey("i", modifierFlags: [])
            XCTAssertTrue(inspector.waitForExistence(timeout: 5))
            let narrower = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                canvas.frame.width < initialWidth - 100
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [narrower], timeout: 5), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
            app.typeKey("i", modifierFlags: [])
            let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                abs(canvas.frame.width - initialWidth) < 2
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        }
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (time.value as? String ?? "") != initialTime
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
    }

    @MainActor
    private func startPlayback() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let play = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        play.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: play)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    private func releaseExpectation() -> XCTNSNotificationExpectation {
        XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.PlayerReleased"),
                                      object: mediaFixtureToken,
                                      notificationCenter: DistributedNotificationCenter.default())
    }

    @MainActor
    func test_deletingPlayingMediaReleasesPlayer() {
        startPlayback()
        let released = releaseExpectation()
        app.typeKey(.delete, modifierFlags: [])
        XCTAssertEqual(XCTWaiter.wait(for: [released], timeout: 8), .completed, "Deleting the playing item must release its player")
        XCTAssertTrue(app.descendants(matching: .any)["mediaPlaybackCanvas"].waitForNonExistence(timeout: 5))
        let trash = app.descendants(matching: .any)["sidebar-recycleBin"]
        XCTAssertTrue(trash.waitForExistence(timeout: 5))
        trash.click()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 5))
    }

    @MainActor
    func test_switchingSidebarScopeReleasesPlayer() {
        startPlayback()
        let released = releaseExpectation()
        let images = app.descendants(matching: .any)["sidebar-media-image"]
        XCTAssertTrue(images.waitForExistence(timeout: 5))
        images.click()
        XCTAssertEqual(XCTWaiter.wait(for: [released], timeout: 8), .completed, "Changing library scope must release the player")
        XCTAssertTrue(app.descendants(matching: .any)["mediaPlaybackCanvas"].waitForNonExistence(timeout: 5))
    }
}

final class AudioPlaybackUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

    @MainActor
    func test_audioOpensAndPlaysInViewer() { verifyPlayback() }
    @MainActor
    func test_audioKeyboardAndReplay() { verifyKeyboardAndReplay() }
    @MainActor
    func test_audioSeekWhilePaused() { verifyPausedSeeking() }
    @MainActor
    func test_audioPlaybackFailureAndRetry() { verifyPlayerFailureAndRetry() }
    @MainActor
    func test_audioInspectorNoteDoesNotStartPlayback() { verifyInspectorNoteKeyboardIsolation() }
    @MainActor
    func test_audioSeekWhilePlaying() { verifySeekingWhilePlaying() }
    @MainActor
    func test_audioProgressAccessibility() { verifyProgressAccessibility() }
    @MainActor
    func test_volumeSliderRemainsAdjustable() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackVolume"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        XCTAssertEqual(slider.label, TestCopy.string("mediaPlaybackVolume"))
        let initialValue = String(describing: slider.value)
        slider.adjust(toNormalizedSliderPosition: 0.3)
        XCTAssertNotEqual(String(describing: slider.value), initialValue)
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).click()
        guard let clickedValue = slider.value as? NSNumber else {
            XCTFail("Volume slider must expose a numeric value")
            return
        }
        app.typeKey(.leftArrow, modifierFlags: [])
        expectation(for: NSPredicate(format: "value != %@", clickedValue), evaluatedWith: slider)
        waitForExpectations(timeout: 4)
        XCTAssertEqual((slider.value as? NSNumber)?.doubleValue ?? -1, clickedValue.doubleValue - 0.05, accuracy: 0.001)
        app.typeKey(.home, modifierFlags: [])
        XCTAssertEqual((slider.value as? NSNumber)?.doubleValue, 0)
        let zeroMute = app.buttons["mediaPlaybackMute"]
        XCTAssertFalse(zeroMute.isSelected)
        zeroMute.click()
        XCTAssertTrue(zeroMute.isSelected)
        XCTAssertEqual(zeroMute.label, TestCopy.string("mediaPlaybackUnmute"))
        zeroMute.click()
        XCTAssertFalse(zeroMute.isSelected)
        XCTAssertEqual((slider.value as? NSNumber)?.doubleValue, 0)
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).click()
        app.typeKey(.end, modifierFlags: [])
        XCTAssertEqual((slider.value as? NSNumber)?.doubleValue, 1)
        captureDesignWindow("slider-volume")
        let mute = app.buttons["mediaPlaybackMute"]
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackMute"))
    }
}

final class MixedMediaNavigationUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestIncludesMixedImage: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_switchingBetweenPlayingVideoAndImageStartsFresh() {
        let video = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.mp4'")).firstMatch
        let image = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.png'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(image.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        away.click()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 5))
        let back = forward ? previous : next
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.click()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let reopened = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [reopened], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        let time = app.staticTexts["mediaPlaybackTime"].value as? String ?? ""
        XCTAssertTrue(time.hasPrefix("00:00"), "Returning to the video should start a new paused session: \(time)")
    }
}

class MixedVideoNavigationUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func verifySwitch(to fileExtension: String, hasPlayer: Bool) {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let video = cells.matching(NSPredicate(format: "label ENDSWITH '.mp4'")).firstMatch
        let other = cells.matching(NSPredicate(format: "label ENDSWITH %@", "." + fileExtension)).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(other.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let timeline = app.sliders["mediaPlaybackPosition"]
        let videoTimeline = timeline.frame
        let videoPlayButton = toggle.frame
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        away.click()
        if hasPlayer {
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 10))
            let otherReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [otherReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"), "The new audio item starts paused")
            XCTAssertEqual(timeline.frame, videoTimeline, "Audio and video must share the timeline geometry")
            XCTAssertEqual(toggle.frame, videoPlayButton)
            toggle.click()
            expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
            waitForExpectations(timeout: 5)
        } else {
            XCTAssertTrue(toggle.waitForNonExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["Mixed navigation document"].waitForExistence(timeout: 10))
        }
        let back = forward ? previous : next
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.click()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let reopened = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [reopened], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        let time = app.staticTexts["mediaPlaybackTime"].value as? String ?? ""
        XCTAssertTrue(time.hasPrefix("00:00"), "Returning to video should start a paused session: \(time)")
    }
}

final class StalePlaybackFailureUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-stale-playback-failure", "1"] }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

    @MainActor
    func test_oldVideoFailureDoesNotInterruptPlayingAudio() { verifyStaleFailure(from: "mp4") }
    @MainActor
    func test_oldAudioFailureDoesNotInterruptPlayingVideo() { verifyStaleFailure(from: "m4a") }

    @MainActor
    private func verifyStaleFailure(from sourceExtension: String) {
        let source = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let videoReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [videoReady], timeout: 10), .completed)
        let next = app.buttons["viewerNextPhoto"]
        (next.exists ? next : app.buttons["viewerPreviousPhoto"]).click()
        let audioTitle = app.staticTexts["mixed-media.m4a"]
        if sourceExtension == "mp4" {
            XCTAssertTrue(audioTitle.waitForExistence(timeout: 10))
        } else {
            XCTAssertTrue(audioTitle.waitForNonExistence(timeout: 10))
        }
        let audioReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [audioReady], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let marker = mediaFixtureRoot.appendingPathComponent("stale-failure-injected")
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.InjectStalePlaybackFailure"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
        let injected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in FileManager.default.fileExists(atPath: marker.path) }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [injected], timeout: 5), .completed, "Old item notification must actually be injected")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        let time = app.staticTexts["mediaPlaybackTime"]
        let initial = time.value as? String ?? ""
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in (time.value as? String ?? "") != initial }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
    }

}

final class VideoAudioNavigationUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_soundAcrossSelectionAndReturn() throws {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let video = cells.matching(NSPredicate(format: "label ENDSWITH '.mp4'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        let volume = app.sliders["mediaPlaybackVolume"]
        let mute = app.buttons["mediaPlaybackMute"]
        func waitForPlayer() {
            XCTAssertTrue(toggle.waitForExistence(timeout: 10))
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: toggle)
            waitForExpectations(timeout: 10)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        }
        waitForPlayer()
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).click()
        let level = try XCTUnwrap(volume.value as? NSNumber)
        XCTAssertGreaterThan(level.doubleValue, 0)
        XCTAssertLessThan(level.doubleValue, 1)
        app.typeKey("m", modifierFlags: [])
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        let next = app.buttons["viewerNextPhoto"]
        (next.exists ? next : app.buttons["viewerPreviousPhoto"]).click()
        XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 10))
        waitForPlayer()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        XCTAssertEqual(volume.value as? NSNumber, level)
        app.sliders["mediaPlaybackPosition"].coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).click()
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 5))
        XCTAssertTrue(video.waitForExistence(timeout: 10))
        video.doubleClick()
        waitForPlayer()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        XCTAssertEqual(volume.value as? NSNumber, level)
    }

    @MainActor
    func test_switchBetweenPlayingVideoAndAudio() { verifySwitch(to: "m4a", hasPlayer: true) }

    @MainActor
    func test_audioSliderArrowKeysDoNotNavigate() { verifySliderArrowKeysDoNotNavigate(sourceExtension: "m4a") }
    @MainActor
    func test_videoSliderArrowKeysDoNotNavigate() { verifySliderArrowKeysDoNotNavigate(sourceExtension: "mp4") }
    @MainActor
    func test_audioSliderKeysKeepPlaying() { verifySliderKeysKeepPlaying(sourceExtension: "m4a") }
    @MainActor
    func test_videoSliderKeysKeepPlaying() { verifySliderKeysKeepPlaying(sourceExtension: "mp4") }
    @MainActor
    func test_audioHomeKeySeeksWhilePlaying() { verifyHomeKeySeeksWhilePlaying(sourceExtension: "m4a") }
    @MainActor
    func test_videoHomeKeySeeksWhilePlaying() { verifyHomeKeySeeksWhilePlaying(sourceExtension: "mp4") }
    @MainActor
    func test_audioEndKeyAndReplay() { verifyEndKeyAndReplay(sourceExtension: "m4a") }
    @MainActor
    func test_videoEndKeyAndReplay() { verifyEndKeyAndReplay(sourceExtension: "mp4") }

    @MainActor
    private func verifyEndKeyAndReplay(sourceExtension: String) {
        let source = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).click()
        app.typeKey(.end, modifierFlags: [])
        let ended = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ended], timeout: 8), .completed)
        XCTAssertGreaterThan((progress.value as? NSNumber)?.doubleValue ?? 0, 14)
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        toggle.click()
        let replayed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [replayed], timeout: 5), .completed)
        XCTAssertLessThan((progress.value as? NSNumber)?.doubleValue ?? 100, 5)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifyHomeKeySeeksWhilePlaying(sourceExtension: String) {
        let source = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let middle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value >= 6"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 5), .completed)
        app.typeKey(.home, modifierFlags: [])
        let returned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value < 4"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [returned], timeout: 5), .completed)
        let afterHome = (progress.value as? NSNumber)?.doubleValue ?? 0
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > %f", afterHome + 0.5), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifySliderKeysKeepPlaying(sourceExtension: String) {
        let source = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let volume = app.sliders["mediaPlaybackVolume"]
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        guard let initialVolume = volume.value as? NSNumber else { XCTFail("Expected numeric volume"); return }
        app.typeKey(.rightArrow, modifierFlags: [])
        let volumeChanged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > %@", initialVolume), object: volume)
        XCTAssertEqual(XCTWaiter.wait(for: [volumeChanged], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).click()
        app.typeKey(.rightArrow, modifierFlags: [])
        let afterSeek = (progress.value as? NSNumber)?.doubleValue ?? 0
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > %f", afterSeek + 0.5), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 6), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifySliderArrowKeysDoNotNavigate(sourceExtension: String) {
        let source = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let title = app.staticTexts["mixed-media.m4a"]
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        if sourceExtension == "m4a" { XCTAssertTrue(title.waitForExistence(timeout: 10)) }
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        for identifier in ["mediaPlaybackVolume", "mediaPlaybackPosition"] {
            let slider = app.sliders[identifier]
            XCTAssertTrue(slider.waitForExistence(timeout: 5))
            slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
            for (key, increases) in [(XCUIKeyboardKey.rightArrow, true), (.leftArrow, false), (.upArrow, true), (.downArrow, false), (.home, false), (.end, true)] {
                guard let value = slider.value as? NSNumber else { XCTFail("Expected numeric slider value for \(identifier)"); return }
                app.typeKey(key, modifierFlags: [])
                let relation = increases ? "value > %@" : "value < %@"
                let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: relation, value), object: slider)
                XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed, "\(key) must adjust \(identifier)")
                if key == .home { XCTAssertEqual((slider.value as? NSNumber)?.doubleValue, 0) }
                if key == .end {
                    let endValue = (slider.value as? NSNumber)?.doubleValue ?? -1
                    if identifier == "mediaPlaybackVolume" { XCTAssertEqual(endValue, 1, accuracy: 0.001) }
                    else { XCTAssertGreaterThan(endValue, 14) }
                }
                XCTAssertEqual(title.exists, sourceExtension == "m4a", "Slider keys must not navigate to the adjacent item")
                XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
            }
        }
    }


    @MainActor
    func test_repeatedSwitchesReleasePreviousPlayer() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let video = cells.matching(NSPredicate(format: "label ENDSWITH '.mp4'")).firstMatch
        let audio = cells.matching(NSPredicate(format: "label ENDSWITH '.m4a'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(audio.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        let back = forward ? previous : next
        for _ in 0..<3 {
            let videoReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [videoReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
            toggle.click()
            expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
            waitForExpectations(timeout: 5)
            let videoReleased = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.PlayerReleased"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
            away.click()
            XCTAssertEqual(XCTWaiter.wait(for: [videoReleased], timeout: 8), .completed)
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 10))
            let audioReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [audioReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
            toggle.click()
            expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
            waitForExpectations(timeout: 5)
            let audioReleased = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.PlayerReleased"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
            back.click()
            XCTAssertEqual(XCTWaiter.wait(for: [audioReleased], timeout: 8), .completed)
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForNonExistence(timeout: 10))
        }
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00"))
    }
}

final class VideoDocumentNavigationUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        (Data("# Mixed navigation document\n\nFixture text.".utf8), "md")
    }
    @MainActor
    func test_switchBetweenPlayingVideoAndDocument() { verifySwitch(to: "md", hasPlayer: false) }
}

class UnavailableVideoUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
              let data = try? Data(contentsOf: url) else { return nil }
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
                  let elapsed = text.components(separatedBy: " / ").first else { return false }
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let replaced = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.MediaReplaced"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.ReplaceMedia"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [replaced], timeout: 5), .completed, "Replacement must preserve size and timestamp while changing file identity")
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let interrupted = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.MediaInterrupted"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.InterruptMedia"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [interrupted], timeout: 5), .completed, "The isolated fixture must actually be removed")
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8), "Removing the active file should stop playback and show recovery")
        XCTAssertFalse(toggle.isEnabled)
        let restored = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.MediaRestored"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.RestoreMedia"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed, "The isolated fixture must be restored before retry")
        app.buttons[TestCopy.string("immersiveRetry")].click()
        let retried = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [retried], timeout: 10), .completed, "Restored media should be playable after retry")
        XCTAssertFalse(failure.exists)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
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
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let corrupted = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.MediaCorrupted"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.CorruptMedia"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
        XCTAssertEqual(XCTWaiter.wait(for: [corrupted], timeout: 5), .completed, "The existing fixture must actually be truncated")
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8), "An in-place change to the playing file must stop playback")
        XCTAssertFalse(toggle.isEnabled)
        let restored = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.MediaRestored"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        DistributedNotificationCenter.default().postNotificationName(Notification.Name("ImageGallery.UITest.RestoreMedia"), object: mediaFixtureToken, userInfo: nil, deliverImmediately: true)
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
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_removedAudioStopsAndRetryRecovers() { verifyInterruptionAndRecovery() }
    @MainActor
    func test_truncatedPlayingAudioStopsAndRecovers() { verifyTruncatedMediaStopsAndRecovers() }
}


class MediaFormatUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    func verifyImportAndPlayback() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20), "The fixture must import into the library")
        cell.doubleClick()
        let play = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        XCTAssertEqual(play.label, TestCopy.string("mediaPlaybackPlay"))
        let time = app.staticTexts["mediaPlaybackTime"]
        let initial = time.value as? String ?? ""
        play.click()
        expectation(for: NSPredicate(format: "value != %@", initial), evaluatedWith: time)
        waitForExpectations(timeout: 6)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }
}

final class SilentMOVPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "silent-h264.mov"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mov")
    }
    @MainActor
    func test_silentH264MOV() { verifyImportAndPlayback() }
}

final class MP3PlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-mp3.mp3"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp3")
    }
    @MainActor
    func test_mp3Audio() { verifyImportAndPlayback() }
}

final class WAVPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-pcm.wav"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "wav")
    }
    @MainActor
    func test_pcmWAV() { verifyImportAndPlayback() }
}

final class AIFFPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-pcm.aiff"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "aiff")
    }
    @MainActor
    func test_pcmAIFF() { verifyImportAndPlayback() }
}

class FullKeyboardPlaybackUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    func verifyTabFromTimelineAndSpace() throws {
        try XCTSkipUnless(NSApplication.shared.isFullKeyboardAccessEnabled, "Requires macOS keyboard navigation")
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let progress = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).click()
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackUnmute"), "Tab from timeline should focus mute")
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
        let hasSkip = app.buttons["mediaPlaybackBackward"].exists
        if hasSkip { app.typeKey(.tab, modifierFlags: []) }
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), object: app.buttons["mediaPlaybackToggle"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        app.typeKey(.space, modifierFlags: [])
        let paused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), object: app.buttons["mediaPlaybackToggle"])
        XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 5), .completed)
        if hasSkip { app.typeKey(.tab, modifierFlags: [.shift]) }
        app.typeKey(.tab, modifierFlags: [.shift])
        let volume = app.sliders["mediaPlaybackVolume"]
        attachBaselineScreenshot(of: app.windows["ImageGallery.MainWindow"], named: "volume-tab-focus")
        guard let volumeBefore = volume.value as? NSNumber else { XCTFail("Expected numeric volume"); return }
        app.typeKey(.leftArrow, modifierFlags: [])
        let volumeChanged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value < %@", volumeBefore), object: volume)
        XCTAssertEqual(XCTWaiter.wait(for: [volumeChanged], timeout: 5), .completed)
        app.typeKey(.tab, modifierFlags: [.shift])
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackMute"))
        app.typeKey(.tab, modifierFlags: [.shift])
        attachBaselineScreenshot(of: app.windows["ImageGallery.MainWindow"], named: "timeline-tab-focus")
        guard let positionBefore = progress.value as? NSNumber else { XCTFail("Expected numeric playback position"); return }
        app.typeKey(.leftArrow, modifierFlags: [])
        let positionChanged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value < %@", positionBefore), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [positionChanged], timeout: 5), .completed)
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
    }
}

final class FullKeyboardAudioPlaybackUITest: FullKeyboardPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_tabAndSpace() throws { try verifyTabFromTimelineAndSpace() }
}

final class FullKeyboardVideoPlaybackUITest: FullKeyboardPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_tabAndSpace() throws { try verifyTabFromTimelineAndSpace() }
}

final class HEVCPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "hevc-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_hevcMP4() { verifyImportAndPlayback() }
}

class DynamicVideoPlaybackUITestBase: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    func verifyDynamicVideoAdvancesAndSeeks() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let frame = app.descendants(matching: .any)["videoPresentedFrame"].firstMatch
        XCTAssertTrue(frame.waitForExistence(timeout: 6), "A running clock alone cannot verify the first frame")
        toggle.click()
        let slider = app.sliders["mediaPlaybackPosition"]
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value >= 2"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 8), .completed)
        slider.adjust(toNormalizedSliderPosition: 0.7)
        let seek = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value >= 4"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [seek], timeout: 6), .completed)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }
}

final class FullHDPlaybackUITest: DynamicVideoPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-1080p.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_fullHDDynamicVideoAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class FourKHEVCPlaybackUITest: DynamicVideoPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-4k-hevc.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_4kHEVCDynamicVideoAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class TenBitHEVCPlaybackUITest: DynamicVideoPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-hevc-10bit.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_10bitHEVCAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class LongAudioPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "long-silence.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_longAudioSeekAndResume() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let slider = app.sliders["mediaPlaybackPosition"]
        slider.adjust(toNormalizedSliderPosition: 0.5)
        let middle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 590 AND value < 610"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 10), .completed)
        let time = app.staticTexts["mediaPlaybackTime"]
        let durationText = time.value as? String ?? ""
        XCTAssertTrue(durationText.contains("20:00") || durationText.contains("19:59"), "Unexpected duration: \(durationText)")
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 601"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
    }
}

final class LongVideoPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "long-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_longVideoSeekAndResume() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let slider = app.sliders["mediaPlaybackPosition"]
        slider.adjust(toNormalizedSliderPosition: 0.5)
        let middle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 590 AND value < 610"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 10), .completed)
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 601"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }
}

final class AudioVideoPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "av-motion.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_audioVideoSeekPauseAndResume() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let slider = app.sliders["mediaPlaybackPosition"]
        slider.adjust(toNormalizedSliderPosition: 0.5)
        let middle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 14 AND value < 16"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 10), .completed)
        let mute = app.buttons["mediaPlaybackMute"]
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 16"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }
}

final class DelayedMediaNavigationUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-delay-media-load", "1"] }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

    @MainActor
    func test_multipleSwitchesDuringLoadingSettleOnTheLastItem() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let video = cells.matching(NSPredicate(format: "label ENDSWITH '.mp4'")).firstMatch
        let audio = cells.matching(NSPredicate(format: "label ENDSWITH '.m4a'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(audio.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        let back = forward ? previous : next
        for _ in 0..<3 {
            away.click()
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 5))
            XCTAssertFalse(toggle.isEnabled, "Audio loading must still be pending when switching back")
            back.click()
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForNonExistence(timeout: 5))
        }
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
        toggle.click()
        let time = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "00:01"), evaluatedWith: time)
        waitForExpectations(timeout: 5)
    }

    @MainActor
    func test_closeWhileLoadingDoesNotInstallAPlayer() {
        let video = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.mp4'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertFalse(toggle.isEnabled, "The test must close before loading finishes")
        let installed = XCTNSNotificationExpectation(name: Notification.Name("ImageGallery.UITest.PlayerInstalled"), object: mediaFixtureToken, notificationCenter: DistributedNotificationCenter.default())
        installed.isInverted = true
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 5))
        XCTAssertEqual(XCTWaiter.wait(for: [installed], timeout: 3), .completed, "A closed viewer must not install a player in the background")
        XCTAssertTrue(video.waitForExistence(timeout: 5))
        video.doubleClick()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    func test_switchAwayWhileLoadingDoesNotAffectCurrentMedia() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let video = cells.matching(NSPredicate(format: "label ENDSWITH '.mp4'")).firstMatch
        let audio = cells.matching(NSPredicate(format: "label ENDSWITH '.m4a'")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(audio.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        let back = forward ? previous : next
        away.click()
        XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 5))
        XCTAssertFalse(toggle.isEnabled, "The test must switch away before the audio load finishes")
        back.click()
        XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForNonExistence(timeout: 5))
        let reopened = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [reopened], timeout: 10), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00"))
    }
}

class NarrowMediaPlaybackUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-viewer", "1"] }
    @MainActor
    func verifyNarrowWindowControls() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertLessThan(window.frame.width, 850, "The test must use a narrow window")
        if type(of: self).additionalLaunchArguments.contains("-uitest-compact-viewer") {
            XCTAssertLessThan(window.frame.height, 570, "The test must use a short window")
        }
        app.typeKey("i", modifierFlags: [])
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 5))
        let canvas = app.descendants(matching: .any)["mediaPlaybackCanvas"]
        let volume = app.sliders["mediaPlaybackVolume"]
        let progress = app.sliders["mediaPlaybackPosition"]
        let time = app.staticTexts["mediaPlaybackTime"]
        for control in [toggle, volume, progress, time] {
            XCTAssertTrue(control.exists)
            XCTAssertGreaterThan(control.frame.width, 0)
            XCTAssertGreaterThanOrEqual(control.frame.minX, canvas.frame.minX - 1)
            XCTAssertLessThanOrEqual(control.frame.maxX, canvas.frame.maxX + 1)
            XCTAssertGreaterThanOrEqual(control.frame.minY, canvas.frame.minY - 1)
            XCTAssertLessThanOrEqual(control.frame.maxY, canvas.frame.maxY + 1)
        }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertTrue(volume.isHittable)
        XCTAssertTrue(progress.isHittable)
        XCTAssertFalse(toggle.frame.intersects(time.frame))
        XCTAssertFalse(toggle.frame.intersects(volume.frame))
        let mute = app.buttons["mediaPlaybackMute"]
        XCTAssertTrue(mute.isHittable)
        XCTAssertGreaterThanOrEqual(mute.frame.width, 24)
        XCTAssertFalse(mute.frame.intersects(volume.frame))
        captureDesignWindow("playback-compact")
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
    }
}

final class NarrowVideoPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_narrowVideoControls() { verifyNarrowWindowControls() }
}

final class NarrowAudioPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_narrowAudioControls() { verifyNarrowWindowControls() }
}

final class CompactVideoPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-compact-viewer", "1"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_compactVideoControls() { verifyNarrowWindowControls() }
}

final class CompactAudioPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-compact-viewer", "1"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_compactAudioControls() { verifyNarrowWindowControls() }
}

class ShortMediaPlaybackUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-short-window", "1"] }

    @MainActor
    func verifyShortWindowControls() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        cell.doubleClick()
        let window = app.windows["ImageGallery.MainWindow"]
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertLessThan(window.frame.height, 570, "The test must use a short window")
        app.typeKey("i", modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any)["photoInfoInspector"].waitForExistence(timeout: 5))
        let canvas = app.descendants(matching: .any)["mediaPlaybackCanvas"]
        let volume = app.sliders["mediaPlaybackVolume"]
        let progress = app.sliders["mediaPlaybackPosition"]
        let time = app.staticTexts["mediaPlaybackTime"]
        for control in [toggle, volume, progress, time] {
            XCTAssertTrue(control.exists)
            XCTAssertGreaterThan(control.frame.height, 0)
            XCTAssertGreaterThanOrEqual(control.frame.minY, canvas.frame.minY - 1)
            XCTAssertLessThanOrEqual(control.frame.maxY, canvas.frame.maxY + 1)
        }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertTrue(volume.isHittable)
        XCTAssertTrue(progress.isHittable)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
    }
}

final class ShortVideoPlaybackUITest: ShortMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }
    @MainActor
    func test_shortVideoControls() { verifyShortWindowControls() }
}

final class ShortAudioPlaybackUITest: ShortMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }
    @MainActor
    func test_shortAudioControls() { verifyShortWindowControls() }
}
