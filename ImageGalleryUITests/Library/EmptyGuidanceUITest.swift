import XCTest

final class EmptyImportGuidanceUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_importOpensPickerAndCancelKeepsEntry() {
        let start = app.buttons["导入文件"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["图库中还没有素材"].exists)
        XCTAssertTrue(app.staticTexts["拖入文件或文件夹，也可按 ⌘O 导入。\n图库保存副本，原文件不变。"].exists)
        XCTAssertEqual(app.buttons["全部素材"].firstMatch.value as? String, "0")
        captureDesignWindow("default-empty")
        start.click()
        let cancel = app.buttons["取消"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 4))
        XCTAssertTrue(start.isHittable)
    }
}

final class EmptyResultsGuidanceUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-narrow-window", "1"] }

    @MainActor
    private func applyRating() {
        app.buttons["libraryToolbarFilter"].click()
        let rating = app.buttons["filterRating-1"]
        XCTAssertTrue(rating.waitForExistence(timeout: 4))
        rating.click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(rating.waitForNonExistence(timeout: 4))
    }

    @MainActor
    private func search() {
        app.typeKey("f", modifierFlags: .command)
        let field = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        app.typeText("absent-ds092")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))
    }

    @MainActor
    private func check(_ title: String, _ name: String, search: Bool, filter: Bool) {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        let hint = search
            ? (filter ? "清除搜索会保留筛选条件，清除筛选会保留搜索词。" : "换个关键词，或清除搜索。")
            : "放宽筛选条件，或清除筛选。"
        XCTAssertTrue(app.staticTexts[hint].exists)
        XCTAssertEqual(app.buttons["清除搜索"].firstMatch.exists, search)
        XCTAssertEqual(app.buttons["清除筛选"].firstMatch.exists, filter)
        XCTAssertFalse(app.buttons["导入文件"].exists)
        captureDesignWindow("guidance-" + name)
    }

    @MainActor
    func test_clearOnlyTheChosenConstraint() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let id = cell.identifier
        app.buttons["sidebar-media-image"].click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 4))
        applyRating()
        check("没有符合筛选条件的素材", "filter", search: false, filter: true)
        search()
        check("没有同时符合搜索和筛选条件的素材", "combined", search: true, filter: true)
        app.buttons["清除筛选"].firstMatch.click()
        check("没有搜索结果", "search", search: true, filter: false)
        app.buttons["清除搜索"].firstMatch.click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 5))

        search()
        applyRating()
        check("没有同时符合搜索和筛选条件的素材", "combined-reverse", search: true, filter: true)
        app.buttons["清除搜索"].firstMatch.click()
        check("没有符合筛选条件的素材", "filter-retained", search: false, filter: true)
        app.buttons["清除筛选"].firstMatch.click()
        XCTAssertTrue(app.groups[id].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["没有符合筛选条件的素材"].waitForNonExistence(timeout: 3))
        captureDesignWindow("guidance-restored")
        let grid = app.scrollViews["nativePhotoGrid"]
        let restored = grid.groups.matching(NSPredicate(format: "identifier == %@ AND label != ''", id)).firstMatch
        print("DS092|grid=\(grid.frame)|cell=\(restored.frame)|selectedScope=\(app.buttons["sidebar-media-image"].isSelected)")
        // A single thumbnail can extend below the short window. Click its
        // visible portion without asking XCTest to scroll the whole cell in.
        let visible = grid.frame.intersection(restored.frame)
        XCTAssertFalse(visible.isEmpty)
        grid.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: visible.midX - grid.frame.minX, dy: visible.midY - grid.frame.minY
        )).click()
        XCTAssertTrue(restored.isSelected)
        XCTAssertTrue(app.buttons["sidebar-media-image"].isSelected)
    }
}
