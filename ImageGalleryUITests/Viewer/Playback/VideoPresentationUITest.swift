import XCTest

final class VideoPresentationUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "preview-sun.mp4"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mp4")
    }

    @MainActor
    func test_skimAndRestore() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        let outside = app.windows["ImageGallery.MainWindow"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        outside.hover()
        let duration = NSPredicate(format: "value CONTAINS '00:15'")
        expectation(for: duration, evaluatedWith: cell)
        waitForExpectations(timeout: 6)
        captureDesignWindow("video-cover")
        cell.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.37)).hover()
        expectation(for: NSPredicate(format: "value CONTAINS '00:0'"), evaluatedWith: cell)
        waitForExpectations(timeout: 5)
        captureDesignWindow("video-hover")
        cell.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.37)).hover()
        expectation(for: NSPredicate(format: "value CONTAINS '00:1' AND NOT (value CONTAINS '00:15')"), evaluatedWith: cell)
        waitForExpectations(timeout: 5)
        captureDesignWindow("video-skim")
        outside.hover()
        expectation(for: duration, evaluatedWith: cell)
        waitForExpectations(timeout: 3)
        XCTAssertFalse(app.buttons["mediaPlaybackToggle"].exists)
    }

    @MainActor
    func test_hoverAndDragVideo() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        let hint = app.staticTexts["mediaPlaybackTimeHint"]
        let clock = app.staticTexts["mediaPlaybackTime"]
        end.hover()
        XCTAssertTrue(hint.waitForExistence(timeout: 3))
        XCTAssertEqual(hint.value as? String, "00:10")
        XCTAssertTrue((clock.value as? String ?? "").hasPrefix("00:00"))
        start.click(forDuration: 0.2, thenDragTo: end)
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:10'"), evaluatedWith: clock)
        waitForExpectations(timeout: 5)
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).hover()
        captureDesignWindow("video-position")
        toggle.click()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 3))
        let thumb = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        let earlier = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        thumb.click(forDuration: 0.2, thenDragTo: earlier)
        expectation(for: NSPredicate(format: "value MATCHES '00:0[3-6] / .*'"), evaluatedWith: clock)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
    }

    @MainActor
    func test_videoTransport() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let forward = app.buttons["mediaPlaybackForward"]
        XCTAssertTrue(forward.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: forward)
        waitForExpectations(timeout: 5)
        forward.click()
        let time = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:10'"), evaluatedWith: time)
        waitForExpectations(timeout: 4)
        let rate = app.descendants(matching: .any)["mediaPlaybackRate"].firstMatch
        let toggle = app.buttons["mediaPlaybackToggle"]
        let backward = app.buttons["mediaPlaybackBackward"]
        for control in [forward, backward, app.buttons["mediaPlaybackMute"], rate] {
            XCTAssertTrue(control.isHittable)
            XCTAssertGreaterThanOrEqual(control.frame.height, 36)
            XCTAssertFalse(control.frame.intersects(toggle.frame))
        }
        XCTAssertGreaterThanOrEqual(time.frame.height, 15)
        XCTAssertFalse(time.frame.intersects(rate.frame))
        rate.click()
        app.menuItems["1.5×"].firstMatch.click()
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertEqual(rate.value as? String, "1.5×")
        captureDesignWindow("video-controls")
        app.buttons["mediaPlaybackBackward"].click()
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:00'"), evaluatedWith: time)
        waitForExpectations(timeout: 4)
    }
}

final class VideoContinuityUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-reduce-motion", "false", "-uitest-delay-media-load", "1"]
    }

    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        VideoPresentationUITest.uiTestImportPayload
    }

    @MainActor
    func test_videoCoverHandoffAndReturn() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        expectation(for: NSPredicate(format: "value CONTAINS '00:15'"), evaluatedWith: cell)
        waitForExpectations(timeout: 5)
        cell.doubleClick()
        let cover = app.descendants(matching: .any)["videoLoadingCover"].firstMatch
        XCTAssertTrue(cover.waitForExistence(timeout: 3))
        captureDesignWindow("video-loading")
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCTAssertTrue(cover.waitForNonExistence(timeout: 4))
        let state = app.staticTexts["uiTestSharedTransitionState"]
        XCTAssertTrue((state.value as? String)?.contains("overlay=true,frame=true") == true, String(describing: state.value))
        app.typeKey("l", modifierFlags: [])
        let clock = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:10'"), evaluatedWith: clock)
        waitForExpectations(timeout: 4)
        app.typeKey(.escape, modifierFlags: [])
        expectation(for: NSPredicate(format: "value CONTAINS 'reverse=true' AND value CONTAINS 'captured=true' AND value CONTAINS 'visible=false'"), evaluatedWith: state)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(cell.isSelected)
    }

    @MainActor
    func test_videoShortcutScopeAndRate() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        let rate = app.descendants(matching: .any)["mediaPlaybackRate"].firstMatch
        app.typeKey("]", modifierFlags: [])
        XCTAssertEqual(rate.value as? String, "1.25×")
        app.typeKey("m", modifierFlags: [])
        XCTAssertEqual(app.buttons["mediaPlaybackMute"].label, TestCopy.string("mediaPlaybackUnmute"))
        app.typeKey("k", modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPause"))
        app.typeKey("[", modifierFlags: [])
        app.typeKey("[", modifierFlags: [])
        XCTAssertEqual(rate.value as? String, "0.75×")
        app.typeKey("\\", modifierFlags: [])
        XCTAssertEqual(rate.value as? String, "1×")
        app.typeKey("k", modifierFlags: [])
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        app.typeKey("j", modifierFlags: [])
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00"))
    }
}

final class PortraitVideoUITest: MediaPlaybackUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "portrait-rotation.mov"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "mov")
    }

    @MainActor
    func test_rotatedVideoShowsFrameAndReturns() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        expectation(for: NSPredicate(format: "value CONTAINS '00:15'"), evaluatedWith: cell)
        waitForExpectations(timeout: 4)
        cell.doubleClick()
        let frame = app.descendants(matching: .any)["videoPresentedFrame"].firstMatch
        XCTAssertTrue(frame.waitForExistence(timeout: 6))
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        app.typeKey("]", modifierFlags: [])
        XCTAssertEqual(app.descendants(matching: .any)["mediaPlaybackRate"].firstMatch.value as? String, "1.25×")
        expectation(for: NSPredicate(format: "value BEGINSWITH '00:07'"), evaluatedWith: app.staticTexts["mediaPlaybackTime"])
        waitForExpectations(timeout: 4)
        captureDesignWindow("video-portrait")
        app.buttons["viewerToolbarBack"].click()
        let state = app.staticTexts["uiTestSharedTransitionState"]
        expectation(for: NSPredicate(format: "value CONTAINS 'reverse=true' AND value CONTAINS 'captured=true'"), evaluatedWith: state)
        waitForExpectations(timeout: 4)
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }
}
