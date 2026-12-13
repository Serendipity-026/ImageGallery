import XCTest

final class ShortcutsDialogPresentationUITest: BaseUITestCase {
    override class var additionalLaunchArguments: [String] { ["-uitest-shortcuts-dialog"] }

    func test_shortcutsDialogIsAccessibleWhenPresentedDirectly() {
        let title = app.staticTexts["appDialogTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), app.debugDescription)
        captureDesignWindow("shortcuts")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(title.waitForNonExistence(timeout: 3))
    }
}

final class SmartFolderDialogPresentationUITest: BaseUITestCase {
    override class var additionalLaunchArguments: [String] { ["-uitest-smart-folder-dialog"] }

    func test_smartFolderDialogIsAccessibleWhenPresentedDirectly() {
        let field = app.textFields["smartFolderName"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.buttons["smartFolderCreate"].isEnabled)
        captureDesignWindow("smart")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 3))
    }

    func test_createSmartFolderWithCapturedFilter() {
        let field = app.textFields["smartFolderName"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        let filterSummary = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "1 星", "1 星")).firstMatch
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
