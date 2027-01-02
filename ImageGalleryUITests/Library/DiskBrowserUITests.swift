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
        func assertNoZoomButtons(_ name: String) {
            let controls = viewer(name).buttons
            for label in [TestCopy.string("zoomPopoverZoomOut"), "适合窗口", TestCopy.string("zoomPopoverZoomIn")] {
                XCTAssertFalse(controls[label].firstMatch.exists)
            }
        }
        let add = app.buttons["addDiskFolder"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.click()
        let panel = app.windows["open-panel"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(root.path + "/")
        app.typeKey(.return, modifierFlags: [])
        let confirm = panel.buttons["OKButton"].firstMatch
        if confirm.waitForExistence(timeout: 3) { confirm.click() }
        let nested = app.buttons["diskTile-Nested"].firstMatch
        XCTAssertTrue(nested.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["diskTile-Asset.xyz"].firstMatch.exists)
        app.buttons["libraryToolbarSearchButton"].firstMatch.click()
        let search = app.textFields["diskSearchField"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        search.click()
        search.typeText("asset")
        XCTAssertTrue(nested.waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.buttons["diskTile-Asset.xyz"].firstMatch.exists)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(nested.waitForExistence(timeout: 4))
        layout(TestCopy.string("layoutModeList"))
        XCTAssertTrue(app.staticTexts["Asset.xyz"].firstMatch.waitForExistence(timeout: 4))
        layout(TestCopy.string("layoutModeSquareFit"))
        XCTAssertTrue(nested.waitForExistence(timeout: 4))
        captureDesignWindow("disk-browser")
        app.buttons["diskTile-01.png"].firstMatch.doubleClick()
        let close = viewer("01.png")
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        assertNoZoomButtons("01.png")
        captureDesignWindow("disk-image")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(viewer("02.md").waitForExistence(timeout: 4))
        assertNoZoomButtons("02.md")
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
                expectation(
                    for: NSPredicate(format: "label == %@", TestCopy.string("mediaPlaybackPause")), evaluatedWith: play)
                waitForExpectations(timeout: 5)
            }
            captureDesignWindow("disk-" + name)
        }
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(viewer("Asset.xyz").exists)
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(viewer("04.mp4").waitForExistence(timeout: 4))
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(viewer("Asset.xyz").waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(viewer("Asset.xyz").waitForNonExistence(timeout: 4))
        XCTAssertTrue(app.buttons["diskTile-Asset.xyz"].firstMatch.isSelected)
        nested.doubleClick()
        layout(TestCopy.string("layoutModeList"))
        XCTAssertTrue(app.staticTexts["Notes.txt"].firstMatch.waitForExistence(timeout: 5))
        try Data([2]).write(to: child.appendingPathComponent("Another.bin"))
        XCTAssertTrue(app.staticTexts["Another.bin"].firstMatch.waitForExistence(timeout: 5))
        app.staticTexts["Notes.txt"].firstMatch.click()
        app.typeKey(.space, modifierFlags: [])
        let quickLook = app.windows[TestCopy.string("diskBrowserQuickLook")].firstMatch
        XCTAssertTrue(quickLook.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(quickLook.waitForNonExistence(timeout: 4))
        XCTAssertFalse(app.buttons["diskDirectory-" + root.lastPathComponent].firstMatch.exists)
        XCTAssertFalse(app.buttons["diskDirectory-Nested"].firstMatch.exists)
        let first = app.staticTexts["Another.bin"].firstMatch.frame
        let second = app.staticTexts["Notes.txt"].firstMatch.frame
        XCTAssertGreaterThanOrEqual(second.midY - first.midY, 36, "Rows must reserve space for both thumbnails")
        captureDesignWindow("disk-directory")
        app.typeKey(.upArrow, modifierFlags: .command)
        layout(TestCopy.string("layoutModeSquareFit"))
        XCTAssertTrue(nested.waitForExistence(timeout: 4))
        app.buttons["sidebar-allPhotos"].firstMatch.click()
        XCTAssertTrue(nested.waitForNonExistence(timeout: 4))
        XCTAssertEqual(photoCellCount(), 0)
    }
}
