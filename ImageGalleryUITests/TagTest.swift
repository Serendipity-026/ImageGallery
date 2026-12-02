//
//  TagTest.swift
//  ImageGalleryUITests
//
//  V6.145 (R-19 P0-1 启动): Flow 5 — 标签管理 (sidebar 标签 section + photo 标签 attach)
//   - 验证: sidebar 标签 section 存在, 列出已有标签
//   - 验证: photo context menu → "添加标签" 弹 picker
//   - 验证: 选 tag → photo.tags 列表更新
//   - 防 regression: 如果 TagPicker / SidebarView tags 改了
//
//  BaseUITestCase 子类 + 内嵌 fixture launch argument
//

import XCTest

final class TagTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_tagSection_existsInSidebar() throws {
        // V6.145: 1 张测试图先 import 进来
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")

        // Native collapsible Section owns the disclosure row and its expanded
        // state/action. Query its pinned Chinese label rather than assuming a
        // custom Button child.
        let tagSection = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "标签"))
            .firstMatch
        XCTAssertTrue(tagSection.waitForExistence(timeout: 3),
                      "Sidebar should expose the tags section")
    }

    func test_tagOverviewToolbarSearchAndNavigation() throws {
        let section = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "标签")).firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 5))
        let allTags = app.descendants(matching: .any)["sidebar-allTags"]
        if !allTags.exists { section.click() }
        XCTAssertTrue(allTags.waitForExistence(timeout: 3))
        allTags.click()
        XCTAssertTrue(app.descendants(matching: .any)["tagOverviewEmpty"].waitForExistence(timeout: 5))
        let container = app.descendants(matching: .any)["tagOverview"]
        XCTAssertTrue(container.waitForExistence(timeout: 3))
        let emptyBounds = app.descendants(matching: .any).matching(identifier: "tagOverviewEmpty")
            .allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        XCTAssertEqual(emptyBounds.midY, container.frame.midY, accuracy: 50,
                       "The tag empty state should be centered in the content area")
        XCTAssertTrue(app.buttons["tagOverviewCreate"].waitForExistence(timeout: 3))
        app.buttons["tagOverviewCreate"].click()
        let name = app.textFields["标签名称"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.typeText("SampleTag")
        name.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "SampleTag")
        ).firstMatch.waitForExistence(timeout: 5))
        allTags.click()
        XCTAssertTrue(app.buttons["tagOverviewCreate"].waitForExistence(timeout: 3))
        let tagCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "tagCard-")).firstMatch
        XCTAssertTrue(tagCard.waitForExistence(timeout: 3))
        let tagOverview = app.descendants(matching: .any)["tagOverview"]
        XCTAssertLessThan(tagCard.frame.minY - tagOverview.frame.minY, 120,
                          "Existing tags should start near the top, not float in the center")
        XCTAssertFalse(app.buttons["tagOverviewSearchButton"].exists)
        let searchButton = app.buttons["libraryToolbarSearchButton"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 3))
        searchButton.click()
        let search = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        search.click()
        search.typeText("unmatched")
        XCTAssertEqual(search.value as? String, "unmatched")
        XCTAssertTrue(app.descendants(matching: .any)["tagOverviewEmpty"].waitForExistence(timeout: 3),
                      "A nonmatching query should filter the tag overview")

        app.descendants(matching: .any)["sidebar-allPhotos"].click()
        XCTAssertTrue(app.descendants(matching: .any)["libraryToolbarViewMode"].waitForExistence(timeout: 3))
        allTags.click()
        XCTAssertTrue(searchButton.waitForExistence(timeout: 3))
        searchButton.click()
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        XCTAssertEqual(search.value as? String, "unmatched", "The search query should remain shared across pages")
    }

    func test_newTagFileMenu_opensCreateAlert() throws {
        let fileMenu = app.menuBars.menuBarItems["文件"]
        XCTAssertTrue(fileMenu.waitForExistence(timeout: 3))
        fileMenu.click()

        let newTagItem = app.menuItems["新建标签…"]
        XCTAssertTrue(newTagItem.waitForExistence(timeout: 3),
                      "Keyboard and VoiceOver users should have a persistent New Tag entry")
        newTagItem.click()

        let dialogTitle = app.staticTexts["新建标签"]
        XCTAssertTrue(dialogTitle.waitForExistence(timeout: 3),
                      "The persistent New Tag entry should route to the existing create form")
        XCTAssertTrue(app.textFields["标签名称"].waitForExistence(timeout: 1),
                      "The New Tag form should expose its name field")
    }
}
