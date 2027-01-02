import AppKit
import XCTest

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
        guard let url = findTestImageURL(named: "silent-h264.mov"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mov")
    }
    @MainActor
    func test_silentH264MOV() { verifyImportAndPlayback() }
}

final class MP3PlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-mp3.mp3"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp3")
    }
    @MainActor
    func test_mp3Audio() { verifyImportAndPlayback() }
}

final class WAVPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-pcm.wav"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "wav")
    }
    @MainActor
    func test_pcmWAV() { verifyImportAndPlayback() }
}

final class AIFFPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "tone-pcm.aiff"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        XCTAssertEqual(
            app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackUnmute"),
            "Tab from timeline should focus mute")
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
        let hasSkip = app.buttons["mediaPlaybackBackward"].exists
        if hasSkip { app.typeKey(.tab, modifierFlags: []) }
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        let playing = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")),
            object: app.buttons["mediaPlaybackToggle"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        app.typeKey(.space, modifierFlags: [])
        let paused = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")),
            object: app.buttons["mediaPlaybackToggle"])
        XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 5), .completed)
        if hasSkip { app.typeKey(.tab, modifierFlags: [.shift]) }
        app.typeKey(.tab, modifierFlags: [.shift])
        let volume = app.sliders["mediaPlaybackVolume"]
        attachBaselineScreenshot(of: app.windows["ImageGallery.MainWindow"], named: "volume-tab-focus")
        guard let volumeBefore = volume.value as? NSNumber else {
            XCTFail("Expected numeric volume")
            return
        }
        app.typeKey(.leftArrow, modifierFlags: [])
        let volumeChanged = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value < %@", volumeBefore), object: volume)
        XCTAssertEqual(XCTWaiter.wait(for: [volumeChanged], timeout: 5), .completed)
        app.typeKey(.tab, modifierFlags: [.shift])
        app.typeKey(.space, modifierFlags: [])
        XCTAssertEqual(app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackMute"))
        app.typeKey(.tab, modifierFlags: [.shift])
        attachBaselineScreenshot(of: app.windows["ImageGallery.MainWindow"], named: "timeline-tab-focus")
        guard let positionBefore = progress.value as? NSNumber else {
            XCTFail("Expected numeric playback position")
            return
        }
        app.typeKey(.leftArrow, modifierFlags: [])
        let positionChanged = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value < %@", positionBefore), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [positionChanged], timeout: 5), .completed)
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
    }
}

final class FullKeyboardAudioPlaybackUITest: FullKeyboardPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "m4a")
    }
    @MainActor
    func test_tabAndSpace() throws { try verifyTabFromTimelineAndSpace() }
}

final class FullKeyboardVideoPlaybackUITest: FullKeyboardPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }
    @MainActor
    func test_tabAndSpace() throws { try verifyTabFromTimelineAndSpace() }
}

final class HEVCPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "hevc-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        guard let url = findTestImageURL(named: "motion-1080p.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }

    @MainActor
    func test_fullHDDynamicVideoAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class FourKHEVCPlaybackUITest: DynamicVideoPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-4k-hevc.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }
    @MainActor
    func test_4kHEVCDynamicVideoAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class TenBitHEVCPlaybackUITest: DynamicVideoPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-hevc-10bit.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }
    @MainActor
    func test_10bitHEVCAdvancesAndSeeks() { verifyDynamicVideoAdvancesAndSeeks() }
}

final class LongAudioPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "long-silence.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        let middle = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > 590 AND value < 610"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 10), .completed)
        let time = app.staticTexts["mediaPlaybackTime"]
        let durationText = time.value as? String ?? ""
        XCTAssertTrue(
            durationText.contains("20:00") || durationText.contains("19:59"), "Unexpected duration: \(durationText)")
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 601"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
    }
}

final class LongVideoPlaybackUITest: MediaFormatUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "long-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        let middle = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > 590 AND value < 610"), object: slider)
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
        guard let url = findTestImageURL(named: "av-motion.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        let middle = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value > 14 AND value < 16"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [middle], timeout: 10), .completed)
        let mute = app.buttons["mediaPlaybackMute"]
        mute.click()
        XCTAssertEqual(mute.label, TestCopy.string("mediaPlaybackUnmute"))
        toggle.click()
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value > 16"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
        toggle.click()
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPlay")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
    }
}
