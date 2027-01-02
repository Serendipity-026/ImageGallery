import AppKit
import XCTest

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
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
    }
}

final class NarrowVideoPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }
    @MainActor
    func test_narrowVideoControls() { verifyNarrowWindowControls() }
}

final class NarrowAudioPlaybackUITest: NarrowMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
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
        expectation(
            for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
    }
}

final class ShortVideoPlaybackUITest: ShortMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-video.mp4"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "mp4")
    }
    @MainActor
    func test_shortVideoControls() { verifyShortWindowControls() }
}

final class ShortAudioPlaybackUITest: ShortMediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "m4a")
    }
    @MainActor
    func test_shortAudioControls() { verifyShortWindowControls() }
}
