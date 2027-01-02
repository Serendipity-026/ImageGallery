import XCTest

/// Each appearance is an independent isolated library. The only deletion
/// performed here targets the imported fixture and is immediately undone.
class MaterialFallbackTestCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }

    @MainActor
    class var appearance: String { "light" }
    @MainActor
    class var mode: String { "material" }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        [
            "-uitest-short-window", "1",
            "-uitest-appearance", appearance,
            "-uitest-increase-contrast", mode == "contrast" ? "YES" : "NO",
            "-uitest-reduce-transparency", mode == "opaque" ? "YES" : "NO"
        ]
    }

    @MainActor
    func verify() {
        let name = type(of: self).appearance + "-" + type(of: self).mode
        let cell = app.groups.matching(NSPredicate(format: "label == %@", "import-fixture-1.png")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        XCTAssertEqual(photoCellCount(), 3)
        // Extend the colored thumbnails under the search surface.
        for _ in 0..<4 { app.typeKey("=", modifierFlags: .command) }
        let third = app.groups.matching(NSPredicate(format: "label == %@", "import-fixture-3.png")).firstMatch
        let artworkFrame = third.frame
        app.typeKey("f", modifierFlags: .command)
        let search = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(artworkFrame.intersects(search.frame), "The panel must cover colored artwork")
        captureDesignWindow(name + "-search")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 4))

        cell.doubleClick()
        let zoom = app.buttons["viewerToolbarZoomIn"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 5))
        zoom.click()
        let feedback = app.descendants(matching: .any)["viewerZoomFeedback"]
        // The readout fades after 1.2 s. Capture before XCTest's one-second
        // existence polling interval consumes the visible part of the animation.
        let deadline = Date().addingTimeInterval(0.8)
        while !feedback.exists && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertEqual(feedback.value as? String, "125%")
        captureDesignWindow(name + "-viewer")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.click()
        app.typeKey(.delete, modifierFlags: [])
        guard let confirm = destructiveConfirmButton(identifier: "confirmRecycleDelete", titles: [TestCopy.string("toolbarMoveToRecycleBin")]) else {
            return XCTFail("Missing fixture deletion sheet")
        }
        captureDesignWindow(name + "-dialog")
        confirm.click()
        XCTAssertTrue(cell.waitForNonExistence(timeout: 5))
        app.buttons["importMessagesButton"].click()
        let undo = app.buttons["toastUndoAction"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        let panel = app.descendants(matching: .any)["messageCenterSurface"]
        XCTAssertTrue(panel.waitForExistence(timeout: 4))
        let dismiss = panel.buttons["toastDismiss"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(undo.frame.height, 28)
        XCTAssertGreaterThanOrEqual(undo.frame.width, 48)
        XCTAssertEqual(undo.frame.midY, dismiss.frame.midY, accuracy: 1)
        let item = XCTAttachment(screenshot: panel.screenshot())
        item.name = "design-" + name + "-messages"
        item.lifetime = .keepAlways
        add(item)
        undo.click()
        XCTAssertTrue(cell.waitForExistence(timeout: 6))
    }
}

final class LightMaterialFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    func test_surfaces() { verify() }
}

final class LightOpaqueFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    override class var mode: String { "opaque" }
    @MainActor
    func test_surfaces() { verify() }
}

final class LightContrastFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    override class var mode: String { "contrast" }
    @MainActor
    func test_surfaces() { verify() }
}

final class DarkMaterialFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    func test_surfaces() { verify() }
}

final class DarkOpaqueFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    override class var mode: String { "opaque" }
    @MainActor
    func test_surfaces() { verify() }
}

final class DarkContrastFallbackUITest: MaterialFallbackTestCase, @unchecked Sendable {
    @MainActor
    override class var appearance: String { "dark" }
    @MainActor
    override class var mode: String { "contrast" }
    @MainActor
    func test_surfaces() { verify() }
}
