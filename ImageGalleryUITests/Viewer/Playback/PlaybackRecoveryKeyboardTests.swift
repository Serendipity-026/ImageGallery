import AppKit
import XCTest

final class PlaybackRecoveryKeyboardTests: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "YES"] }

    @MainActor
    func test_spaceRetriesAfterPlaybackFailure() throws {
        try XCTSkipUnless(NSApplication.shared.isFullKeyboardAccessEnabled, "Requires macOS keyboard navigation")
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"), object: mediaFixtureToken,
            userInfo: nil, deliverImmediately: true
        )
        XCTAssertTrue(app.buttons[TestCopy.string("immersiveRetry")].waitForExistence(timeout: 5))
        XCTAssertFalse(toggle.isEnabled)
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(app.buttons[TestCopy.string("immersiveRetry")].exists)
    }
}

final class PlaybackExternalKeyboardTests: UnavailableVideoUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-unavailable-media", "missing"] }

    @MainActor
    func test_tabAndSpaceRequestExternalOpenOfMissingFile() throws {
        try XCTSkipUnless(NSApplication.shared.isFullKeyboardAccessEnabled, "Requires macOS keyboard navigation")
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        cell.doubleClick()
        XCTAssertTrue(app.buttons[TestCopy.string("openInDefaultApp")].waitForExistence(timeout: 10))
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.space, modifierFlags: [])
        let message = app.descendants(matching: .any).matching(NSPredicate(
            format: "label CONTAINS %@ OR value CONTAINS %@", TestCopy.format("externalMediaOpenFailed", "import-fixture.mp4"), TestCopy.format("externalMediaOpenFailed", "import-fixture.mp4")
        )).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 4), app.debugDescription)
        XCTAssertFalse(app.buttons["mediaPlaybackToggle"].isEnabled)
    }
}
