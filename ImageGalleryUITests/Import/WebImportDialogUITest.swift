import XCTest

final class WebImageDialogUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-web-image-dialogs", "-uitest-narrow-window", "-uitest-appearance", "light"] }

    @MainActor
    func test_cancellingShowsNextConfirmationAfterDismissal() {
        let confirm = app.buttons["confirmWebImageImport"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        let first = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "first.example.com")).firstMatch
        XCTAssertTrue(first.exists, app.debugDescription)
        assertDialogBounds(confirm)
        captureDesignWindow("web-image")
        app.typeKey(.escape, modifierFlags: [])
        let second = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "second.example.com")).firstMatch
        XCTAssertTrue(second.waitForExistence(timeout: 5), "The next batch should appear after the first sheet closes")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
    }
}

final class WebPageDialogUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-web-page-dialog", "-uitest-narrow-window", "-uitest-appearance", "dark"] }

    @MainActor
    func test_cancelWebPageConfirmation() {
        let confirm = app.buttons["confirmWebPageImport"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "Test page")).firstMatch.exists, app.debugDescription)
        assertDialogBounds(confirm)
        captureDesignWindow("web-page")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
    }
}
