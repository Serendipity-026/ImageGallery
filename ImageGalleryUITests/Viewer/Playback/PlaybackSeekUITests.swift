import XCTest

final class UnseekablePlaybackTests: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-no-seek-range", "1"] }

    @MainActor
    func test_durationAloneDoesNotEnableSeeking() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        toggle.click()
        let elapsed = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value MATCHES %@", "00:0[1-6] / 00:1[0-9]"), evaluatedWith: elapsed)
        waitForExpectations(timeout: 8)
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.exists)
        XCTAssertFalse(slider.isEnabled)
    }
}

final class PartialPlaybackTests: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-partial-seek-range", "1"] }

    @MainActor
    func test_interruptedSeekRestoresTimeAndNextSeekStaysWithinWindow() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let slider = app.sliders["mediaPlaybackPosition"]
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5)).click()
        let warning = app.staticTexts["mediaSeekInterrupted"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertTrue((app.staticTexts["mediaPlaybackTime"].value as? String ?? "").hasPrefix("00:00 /"))
        app.typeKey(.end, modifierFlags: [])
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        let elapsed = app.staticTexts["mediaPlaybackTime"]
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "00:06 /"), evaluatedWith: elapsed)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(app.buttons["mediaPlaybackToggle"].label, TestCopy.string("mediaPlaybackPlay"))
    }
}
