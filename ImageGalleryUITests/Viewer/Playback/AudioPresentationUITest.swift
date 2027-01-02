import XCTest

final class AudioPresentationUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { AudioPlaybackUITest.uiTestImportPayload }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }

    @MainActor
    func test_audioPreviewTransitionAndControls() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        let outside = app.windows["ImageGallery.MainWindow"].coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.1))
        outside.hover()
        let duration = NSPredicate(format: "value CONTAINS '00:15'")
        expectation(for: duration, evaluatedWith: cell)
        waitForExpectations(timeout: 6)
        captureDesignWindow("audio-grid")
        cell.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).hover()
        expectation(for: NSPredicate(format: "value CONTAINS '00:0'"), evaluatedWith: cell)
        waitForExpectations(timeout: 4)
        XCTAssertFalse(app.buttons["mediaPlaybackToggle"].exists)
        outside.hover()
        expectation(for: duration, evaluatedWith: cell)
        waitForExpectations(timeout: 4)
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'overlay=true,frame=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        let time = app.staticTexts["mediaPlaybackTime"]
        app.typeKey("l", modifierFlags: [])
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:10'"), evaluatedWith: time)
        waitForExpectations(timeout: 4)
        app.typeKey("j", modifierFlags: [])
        app.typeKey("]", modifierFlags: [])
        let rate = app.descendants(matching: .any)["mediaPlaybackRate"].firstMatch
        XCTAssertEqual(rate.value as? String, "1.25×")
        let slider = app.sliders["mediaPlaybackPosition"]
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
        start.click(forDuration: 0.2, thenDragTo: end)
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:08'"), evaluatedWith: time)
        waitForExpectations(timeout: 4)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).hover()
        XCTAssertTrue(app.staticTexts["mediaPlaybackTimeHint"].waitForExistence(timeout: 3))
        captureDesignWindow("audio-position")
        outside.hover()
        app.typeKey("m", modifierFlags: [])
        XCTAssertEqual(app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackUnmute"))
        app.typeKey("k", modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        captureDesignWindow("audio-playback")
        app.buttons["viewerToolbarBack"].click()
        expectation(for: NSPredicate(format: "value CONTAINS 'reverse=true' AND value CONTAINS 'visible=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(cell.isSelected)
    }
}

final class AudioArtworkUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "artwork-tone.mp3"), let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp3")
    }

    @MainActor
    func test_embeddedArtworkAndArtist() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        XCTAssertTrue(app.buttons["mediaPlaybackToggle"].wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCTAssertTrue(app.staticTexts["测试音频"].waitForExistence(timeout: 4))
        captureDesignWindow("audio-artwork")
    }
}
