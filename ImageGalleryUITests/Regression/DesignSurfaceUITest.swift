import XCTest

/// Reuse the same fixture and navigation path in two independent app stores.
/// Only the target window is captured, including for the Settings scene.
class DesignSurfaceTestCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    class var appearance: String { "light" }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", appearance] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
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

        main.descendants(matching: .any)["sidebar-media-image"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 4))
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(cell.waitForNonExistence(timeout: 4))
        capture("navigation", in: main)
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(cell.waitForExistence(timeout: 4))
        main.descendants(matching: .any)["sidebar-allPhotos"].click()

        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 5))
        capture("settings", in: settings)
        let general = settings.buttons[TestCopy.string("settingsCategoryGeneral")]
        let library = settings.buttons[TestCopy.string("settingsCategoryLibrary")]
        general.click()
        library.hover()
        capture("hover", in: settings)
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(settings.buttons["settingsCreateLibraryBackup"].waitForExistence(timeout: 4))
        capture("focus", in: settings)
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(settings.buttons["settingsResetAllButton"].waitForExistence(timeout: 4))
        capture("return", in: settings)
    }
}

final class LightDesignSurfaceUITest: DesignSurfaceTestCase, @unchecked Sendable {
    @MainActor
    func test_lightSurfaces() { captureSurfaces() }
}

final class DarkDesignSurfaceUITest: DesignSurfaceTestCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    func test_darkSurfaces() { captureSurfaces() }
}

/// Match the Phase 19 photography reference in both appearances.
class ArtworkSurfaceTestCase: DesignSurfaceTestCase, @unchecked Sendable {
    @MainActor
    override class var uiTestImportFixtureCount: Int { 1 }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "apollo.jpg"),
              let data = try? Data(contentsOf: url), data.count <= 96 * 1024 else {
            XCTFail("The Phase 19 Apollo reference must fit the isolated import payload")
            return nil
        }
        return (data, "jpg")
    }

    @MainActor
    func captureArtwork() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let mode = type(of: self).appearance
        let filter = app.buttons["libraryToolbarFilter"]
        let messages = app.buttons["importMessagesButton"]
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        let initial = filter.frame
        let window = app.windows["ImageGallery.MainWindow"]
        print("DS-03.3", window.frame, sidebar.frame, messages.frame, initial)
        captureDesignWindow("optical-" + mode)
        XCTAssertEqual(initial.size, CGSize(width: 32, height: 32))
        XCTAssertEqual(messages.frame.size, initial.size)
        XCTAssertEqual(initial.midY, messages.frame.midY, accuracy: 1)
        XCTAssertEqual(sidebar.frame.height, 28, accuracy: 1)
        // Outside the 16 pt symbol, inside the leading edge of the label.
        filter.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["filterMediaKind-image"].click()
        let save = panel.buttons["activeFiltersCreateSmartFolder"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        XCTAssertTrue(save.isHittable)
        XCTAssertTrue(panel.frame.contains(save.frame))
        XCTAssertEqual(filter.frame, initial)
        XCTAssertEqual(messages.frame.size, initial.size)
        XCTAssertTrue(filter.isHittable)
        captureDesignWindow("active-" + mode)
        app.buttons["libraryFilterClose"].click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
        app.typeKey("f", modifierFlags: .command)
        let search = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        print("DS-03.3 search", search.frame)
        captureDesignWindow("overlay-" + mode)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 4))
        cell.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        captureDesignWindow("artwork-" + mode)
    }
}

final class LightArtworkSurfaceUITest: ArtworkSurfaceTestCase, @unchecked Sendable {
    @MainActor
    func test_lightArtwork() { captureArtwork() }
}

final class DarkArtworkSurfaceUITest: ArtworkSurfaceTestCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    func test_darkArtwork() { captureArtwork() }
}
