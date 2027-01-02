import AppKit
import XCTest

final class VideoPlaybackUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
            let data = try? Data(contentsOf: url)
        else { return nil }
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
        let positioned = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value MATCHES %@", "00:0[6-8] / .*"), object: time)
        XCTAssertEqual(
            XCTWaiter.wait(for: [positioned], timeout: 5), .completed,
            "Pointer click did not seek: \(time.value ?? "missing")")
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
        guard let before = slider.value as? NSNumber else {
            XCTFail("Expected numeric slider value")
            return
        }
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
            let narrower = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in
                    canvas.frame.width < initialWidth - 100
                }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [narrower], timeout: 5), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
            app.typeKey("i", modifierFlags: [])
            let restored = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in
                    abs(canvas.frame.width - initialWidth) < 2
                }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        }
        let advancing = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in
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
        XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.PlayerReleased"),
            object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
    }

    @MainActor
    func test_deletingPlayingMediaReleasesPlayer() {
        startPlayback()
        let released = releaseExpectation()
        app.typeKey(.delete, modifierFlags: [])
        XCTAssertEqual(
            XCTWaiter.wait(for: [released], timeout: 8), .completed, "Deleting the playing item must release its player"
        )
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
        XCTAssertEqual(
            XCTWaiter.wait(for: [released], timeout: 8), .completed, "Changing library scope must release the player")
        XCTAssertTrue(app.descendants(matching: .any)["mediaPlaybackCanvas"].waitForNonExistence(timeout: 5))
    }
}

final class AudioPlaybackUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
            let data = try? Data(contentsOf: url)
        else { return nil }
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
            let data = try? Data(contentsOf: url)
        else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_switchingBetweenPlayingVideoAndImageStartsFresh() {
        let video = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.mp4'")
        ).firstMatch
        let image = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.png'")
        ).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        XCTAssertTrue(image.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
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
