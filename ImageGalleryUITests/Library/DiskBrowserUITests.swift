import XCTest

final class DiskBrowserUITests: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func testBrowseFolderInPlace() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let child = root.appendingPathComponent("Nested", isDirectory: true)
        try fm.createDirectory(at: child, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try Data("sample".utf8).write(to: child.appendingPathComponent("Notes.txt"))
        try Data([1]).write(to: root.appendingPathComponent("Asset.xyz"))
        try Self.makeFallbackFixturePNG().write(to: root.appendingPathComponent("01.png"))
        try Data("# Reference\n\nA sample document.".utf8).write(to: root.appendingPathComponent("02.md"))
        for (source, target) in [("sample-audio.m4a", "03.m4a"), ("sample-video.mp4", "04.mp4")] {
            let url = try XCTUnwrap(Self.findTestImageURL(named: source))
            try fm.copyItem(at: url, to: root.appendingPathComponent(target))
        }
        XCTAssertTrue(app.buttons["diskVolume-/"].firstMatch.waitForExistence(timeout: 8))
        func layout(_ name: String) {
            app.descendants(matching: .any)["libraryToolbarViewMode"].firstMatch.click()
            app.menuItems[name].firstMatch.click()
        }
        func viewer(_ name: String) -> XCUIElement {
            app.descendants(matching: .any)["diskViewer-" + name].firstMatch
        }
        let add = app.buttons["addDiskFolder"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.click()
        let panel = app.windows["open-panel"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(root.path + "/")
        app.typeKey(.return, modifierFlags: [])
        panel.buttons["OKButton"].firstMatch.click()
        let nested = app.buttons["diskTile-Nested"].firstMatch
        XCTAssertTrue(nested.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["diskTile-Asset.xyz"].firstMatch.exists)
        layout("列表")
        XCTAssertTrue(app.staticTexts["Asset.xyz"].firstMatch.waitForExistence(timeout: 4))
        layout("网格")
        XCTAssertTrue(nested.waitForExistence(timeout: 4))
        captureDesignWindow("disk-browser")
        app.buttons["diskTile-01.png"].firstMatch.doubleClick()
        let close = viewer("01.png")
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        captureDesignWindow("disk-image")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(viewer("02.md").waitForExistence(timeout: 4))
        captureDesignWindow("disk-document")
        for name in ["03.m4a", "04.mp4", "Asset.xyz"] {
            app.typeKey(.rightArrow, modifierFlags: [])
            XCTAssertTrue(viewer(name).waitForExistence(timeout: 4))
            if name != "Asset.xyz" {
                let play = app.buttons["mediaPlaybackToggle"].firstMatch
                XCTAssertTrue(play.waitForExistence(timeout: 5))
                expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: play)
                waitForExpectations(timeout: 5)
                app.typeKey(.space, modifierFlags: [])
                expectation(for: NSPredicate(format: "label == %@", "暂停"), evaluatedWith: play)
                waitForExpectations(timeout: 5)
            }
            captureDesignWindow("disk-" + name)
        }
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(viewer("Asset.xyz").exists)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(viewer("Asset.xyz").waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.buttons["diskTile-Asset.xyz"].firstMatch.isSelected)
        nested.doubleClick()
        layout("列表")
        XCTAssertTrue(app.staticTexts["Notes.txt"].firstMatch.waitForExistence(timeout: 5))
        try Data([2]).write(to: child.appendingPathComponent("Another.bin"))
        XCTAssertTrue(app.staticTexts["Another.bin"].firstMatch.waitForExistence(timeout: 5))
        app.staticTexts["Notes.txt"].firstMatch.click()
        app.typeKey(.space, modifierFlags: [])
        let quickLook = app.windows["快速查看"].firstMatch
        XCTAssertTrue(quickLook.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(quickLook.waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.buttons["diskDirectory-Nested"].firstMatch.waitForExistence(timeout: 5))
        captureDesignWindow("disk-directory")
        app.buttons["diskDirectory-" + root.lastPathComponent].firstMatch.click()
        layout("网格")
        XCTAssertTrue(nested.waitForExistence(timeout: 4))
        app.buttons["sidebar-allPhotos"].firstMatch.click()
        XCTAssertTrue(nested.waitForNonExistence(timeout: 4))
        XCTAssertEqual(photoCellCount(), 0)
    }
}
