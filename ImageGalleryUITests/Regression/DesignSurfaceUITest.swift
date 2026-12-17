import XCTest

/// Reuse the same fixture and navigation path in two independent app stores.
/// Only the target window is captured, including for the Settings scene.
class DesignSurfaceTestCase: BaseUITestCase {
    class var appearance: String { "light" }
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", appearance] }
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func captureSurfaces() {
        let main = app.windows["ImageGallery.MainWindow"]
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let mode = type(of: self).appearance
        func capture(_ name: String, in window: XCUIElement) {
            let item = XCTAttachment(screenshot: window.screenshot())
            item.name = "surface-\(name)-\(mode)"
            item.lifetime = .keepAlways
            add(item)
        }

        cell.click()
        capture("library", in: main)
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["sidebar-allPhotos"].exists)
        capture("panels", in: main)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 4))

        XCTAssertTrue(cell.isSelected)
        cell.doubleClick()
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        capture("viewer", in: main)
        back.click()
        XCTAssertTrue(back.waitForNonExistence(timeout: 4))
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.click()
        app.typeKey("r", modifierFlags: [.command, .shift])
        let field = app.textFields["batchRenameTemplate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        capture("dialog", in: main)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 5))
        capture("settings", in: settings)
    }
}

final class LightDesignSurfaceUITest: DesignSurfaceTestCase {
    func test_lightSurfaces() { captureSurfaces() }
}

final class DarkDesignSurfaceUITest: DesignSurfaceTestCase {
    override class var appearance: String { "dark" }
    func test_darkSurfaces() { captureSurfaces() }
}
