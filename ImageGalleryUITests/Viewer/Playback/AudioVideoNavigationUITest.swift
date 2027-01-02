import AppKit
import XCTest

final class VideoAudioNavigationUITest: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
            let data = try? Data(contentsOf: url)
        else { return nil }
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
        let source = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)
        ).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).click()
        app.typeKey(.end, modifierFlags: [])
        let ended = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ended], timeout: 8), .completed)
        XCTAssertGreaterThan((progress.value as? NSNumber)?.doubleValue ?? 0, 14)
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        toggle.click()
        let replayed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [replayed], timeout: 5), .completed)
        XCTAssertLessThan((progress.value as? NSNumber)?.doubleValue ?? 100, 5)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifyHomeKeySeeksWhilePlaying(sourceExtension: String) {
        let source = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)
        ).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let middle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value >= 6"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 5), .completed)
        app.typeKey(.home, modifierFlags: [])
        let returned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value < 4"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [returned], timeout: 5), .completed)
        let afterHome = (progress.value as? NSNumber)?.doubleValue ?? 0
        let advancing = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > %f", afterHome + 0.5), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifySliderKeysKeepPlaying(sourceExtension: String) {
        let source = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)
        ).firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 20))
        source.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        let volume = app.sliders["mediaPlaybackVolume"]
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        guard let initialVolume = volume.value as? NSNumber else {
            XCTFail("Expected numeric volume")
            return
        }
        app.typeKey(.rightArrow, modifierFlags: [])
        let volumeChanged = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > %@", initialVolume), object: volume)
        XCTAssertEqual(XCTWaiter.wait(for: [volumeChanged], timeout: 5), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        let progress = app.sliders["mediaPlaybackPosition"]
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).click()
        app.typeKey(.rightArrow, modifierFlags: [])
        let afterSeek = (progress.value as? NSNumber)?.doubleValue ?? 0
        let advancing = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > %f", afterSeek + 0.5), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 6), .completed)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        XCTAssertEqual(app.staticTexts["mixed-media.m4a"].exists, sourceExtension == "m4a")
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }

    @MainActor
    private func verifySliderArrowKeysDoNotNavigate(sourceExtension: String) {
        let source = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label ENDSWITH %@", "." + sourceExtension)
        ).firstMatch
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
            for (key, increases) in [
                (XCUIKeyboardKey.rightArrow, true), (.leftArrow, false), (.upArrow, true), (.downArrow, false),
                (.home, false), (.end, true),
            ] {
                guard let value = slider.value as? NSNumber else {
                    XCTFail("Expected numeric slider value for \(identifier)")
                    return
                }
                app.typeKey(key, modifierFlags: [])
                let relation = increases ? "value > %@" : "value < %@"
                let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: relation, value), object: slider)
                XCTAssertEqual(
                    XCTWaiter.wait(for: [changed], timeout: 5), .completed, "\(key) must adjust \(identifier)")
                if key == .home { XCTAssertEqual((slider.value as? NSNumber)?.doubleValue, 0) }
                if key == .end {
                    let endValue = (slider.value as? NSNumber)?.doubleValue ?? -1
                    if identifier == "mediaPlaybackVolume" {
                        XCTAssertEqual(endValue, 1, accuracy: 0.001)
                    } else {
                        XCTAssertGreaterThan(endValue, 14)
                    }
                }
                XCTAssertEqual(
                    title.exists, sourceExtension == "m4a", "Slider keys must not navigate to the adjacent item")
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
            let videoReady = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [videoReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
            toggle.click()
            expectation(
                for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
            waitForExpectations(timeout: 5)
            let videoReleased = XCTNSNotificationExpectation(
                name: Notification.Name("ImageGallery.UITest.PlayerReleased"), object: mediaFixtureToken,
                notificationCenter: DistributedNotificationCenter.default())
            away.click()
            XCTAssertEqual(XCTWaiter.wait(for: [videoReleased], timeout: 8), .completed)
            XCTAssertTrue(app.staticTexts["mixed-media.m4a"].waitForExistence(timeout: 10))
            let audioReady = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == true"), object: toggle)
            XCTAssertEqual(XCTWaiter.wait(for: [audioReady], timeout: 10), .completed)
            XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
            toggle.click()
            expectation(
                for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
            waitForExpectations(timeout: 5)
            let audioReleased = XCTNSNotificationExpectation(
                name: Notification.Name("ImageGallery.UITest.PlayerReleased"), object: mediaFixtureToken,
                notificationCenter: DistributedNotificationCenter.default())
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
