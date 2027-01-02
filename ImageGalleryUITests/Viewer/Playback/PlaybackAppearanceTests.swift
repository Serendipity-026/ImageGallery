import XCTest

class PlaybackAppearanceTestCase: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else {
            XCTFail("Missing bundled audio fixture")
            return nil
        }
        return (data, "m4a")
    }

    @MainActor
    func captureAudioControls(_ name: String) {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let play = app.buttons["mediaPlaybackToggle"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        XCTAssertEqual(play.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertTrue(play.isHittable)
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.frame.contains(play.frame))
        attachBaselineScreenshot(of: window, named: name)
    }
}

final class LightPlaybackAppearanceTests: PlaybackAppearanceTestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "light"] }
    @MainActor
    func test_lightAudioControls() { captureAudioControls("audio-light") }
}

final class DarkPlaybackAppearanceTests: PlaybackAppearanceTestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "dark"] }
    @MainActor
    func test_darkAudioControls() { captureAudioControls("audio-dark") }
}
