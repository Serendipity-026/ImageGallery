import AppKit
import XCTest

class MixedVideoNavigationUITestBase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"),
            let data = try? Data(contentsOf: url)
        else { return nil }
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
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let next = app.buttons["viewerNextPhoto"]
        let previous = app.buttons["viewerPreviousPhoto"]
        let forward = next.exists
        let away = forward ? next : previous
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        away.click()
        if hasPlayer {
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 10))
            let otherReady = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [otherReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"), "The new audio item starts paused")
            XCTAssertEqual(timeline.frame, videoTimeline, "Audio and video must share the timeline geometry")
            XCTAssertEqual(toggle.frame, videoPlayButton)
            toggle.click()
            expectation(
                for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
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
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "m4a")
    }

    @MainActor
    func test_oldVideoFailureDoesNotInterruptPlayingAudio() { verifyStaleFailure(from: "mp4") }
    @MainActor
    func test_oldAudioFailureDoesNotInterruptPlayingVideo() { verifyStaleFailure(from: "m4a") }

    @MainActor
    private func verifyStaleFailure(from sourceExtension: String) {
        let source = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)
        ).firstMatch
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
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let marker = mediaFixtureRoot.appendingPathComponent("stale-failure-injected")
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InjectStalePlaybackFailure"), object: mediaFixtureToken,
            userInfo: nil, deliverImmediately: true)
        let injected = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in FileManager.default.fileExists(atPath: marker.path) }, object: nil)
        XCTAssertEqual(
            XCTWaiter.wait(for: [injected], timeout: 5), .completed, "Old item notification must actually be injected")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        let time = app.staticTexts["mediaPlaybackTime"]
        let initial = time.value as? String ?? ""
        let advancing = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in (time.value as? String ?? "") != initial }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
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

final class DelayedMediaNavigationUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-delay-media-load", "1"] }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
            let data = try? Data(contentsOf: url)
        else { return nil }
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
        let video = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH '.mp4'")
        ).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertFalse(toggle.isEnabled, "The test must close before loading finishes")
        let installed = XCTNSNotificationExpectation(
            name: Notification.Name("ImageGallery.UITest.PlayerInstalled"), object: mediaFixtureToken,
            notificationCenter: DistributedNotificationCenter.default())
        installed.isInverted = true
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 5))
        XCTAssertEqual(
            XCTWaiter.wait(for: [installed], timeout: 3), .completed,
            "A closed viewer must not install a player in the background")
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
