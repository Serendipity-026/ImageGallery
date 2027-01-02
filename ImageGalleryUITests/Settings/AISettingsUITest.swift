import XCTest

final class AISettingsUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func testLocalCheckAndRefresh() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        app.menuItems[TestSystemCopy.settingsMenuItem.text].click()
        let window = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        let tab = window.buttons["settingsNavigation-intelligence"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5))
        tab.click()
        let ready = window.staticTexts[TestCopy.string("aiReady")]
        XCTAssertTrue(ready.waitForExistence(timeout: 12))
        XCTAssertFalse(window.staticTexts["aiStatus-codex"].exists)
        attachBaselineScreenshot(of: window, named: "design-local-default")
        let disclosure = window.disclosureTriangles.firstMatch
        disclosure.click()
        for engine in ["codex", "deepSeek", "workBuddy"] {
            XCTAssertTrue(window.staticTexts["aiStatus-\(engine)"].waitForExistence(timeout: 4))
        }
        let refresh = window.buttons["aiRefresh"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 5))
        refresh.click()
        XCTAssertTrue(ready.waitForExistence(timeout: 12))
        attachBaselineScreenshot(of: window, named: "ai01-local")
        disclosure.click()
        XCTAssertTrue(window.staticTexts["aiStatus-codex"].waitForNonExistence(timeout: 4))
        window.buttons[TestCopy.string("settingsCategoryBrowser")].click()
        XCTAssertFalse(refresh.exists)
    }
}
