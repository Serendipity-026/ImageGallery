import XCTest

final class ShortcutsDialogPresentationUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-shortcuts-dialog", "-uitest-narrow-window", "-uitest-appearance", "light"] }

    @MainActor
    func test_shortcutsDialogIsAccessibleWhenPresentedDirectly() {
        let title = app.staticTexts["appDialogTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), app.debugDescription)
        let done = app.buttons["shortcutsDone"]
        XCTAssertTrue(done.isHittable)
        assertDialogBounds(done)
        XCTAssertEqual(done.frame.midX, app.sheets.firstMatch.frame.midX, accuracy: 1)
        captureDesignWindow("shortcuts")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(title.waitForNonExistence(timeout: 3))
    }
}

final class SmartFolderDialogPresentationUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-smart-folder-dialog", "-uitest-narrow-window", "-uitest-appearance", "light"] }

    @MainActor
    func test_smartFolderDialogIsAccessibleWhenPresentedDirectly() {
        let field = app.textFields["smartFolderName"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.buttons["smartFolderCreate"].isEnabled)
        assertDialogBounds(app.buttons["smartFolderCreate"])
        captureDesignWindow("smart")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_createSmartFolderWithCapturedFilter() {
        let field = app.textFields["smartFolderName"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        let filterSummary = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", TestCopy.string("ratingStarsOne"), TestCopy.string("ratingStarsOne"))).firstMatch
        XCTAssertTrue(filterSummary.exists)
        field.click()
        field.typeText("Test Smart Folder")
        let create = app.buttons["smartFolderCreate"]
        XCTAssertTrue(create.isEnabled)
        create.click()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        let folder = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Test Smart Folder")).firstMatch
        XCTAssertTrue(folder.waitForExistence(timeout: 5), app.debugDescription)
    }
}
