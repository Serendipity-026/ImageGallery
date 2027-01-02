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

final class TagTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_longTagListsExpandInFilterAndPhotoInspector() {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        for index in 1...9 {
            app.menuBars.menuBarItems[TestSystemCopy.fileMenu.text].click()
            app.menuItems[TestCopy.string("newTag") + "…"].click()
            let field = app.textFields[TestCopy.string("tagNamePlaceholder")]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.typeText(String(format: "TestTag%02d", index))
            field.typeKey(.return, modifierFlags: [])
            XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        }
        app.descendants(matching: .any)["sidebar-allPhotos"].click()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        app.buttons["libraryToolbarFilter"].click()
        let filterPanel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(filterPanel.waitForExistence(timeout: 5))
        assertTagExpansion(in: filterPanel)
        filterPanel.buttons["libraryFilterClose"].click()
        XCTAssertTrue(filterPanel.waitForNonExistence(timeout: 3))
        photo.doubleClick()
        let inspectorButton = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspectorButton.waitForExistence(timeout: 5))
        inspectorButton.click()
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 5))
        assertTagExpansion(in: inspector)
        let tag = inspector.buttons["#TestTag01"]
        let originalSize = tag.frame.size
        tag.click()
        XCTAssertTrue(tag.isSelected)
        XCTAssertEqual(tag.frame.size, originalSize)
        captureDesignWindow("asset-tags")
        tag.click()
        XCTAssertFalse(tag.isSelected)
    }

    @MainActor
    private func assertTagExpansion(in panel: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let more = panel.buttons["inspectorTagExpansion"]
        let lastTag = panel.buttons["#TestTag09"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertGreaterThanOrEqual(more.frame.height, 24, file: file, line: line)
        XCTAssertFalse(lastTag.exists, file: file, line: line)
        XCTAssertEqual(more.label, TestCopy.string("filterShowAll"), file: file, line: line)
        more.click()
        XCTAssertTrue(lastTag.waitForExistence(timeout: 3), file: file, line: line)
        let less = panel.buttons["inspectorTagExpansion"]
        XCTAssertTrue(less.waitForExistence(timeout: 3), file: file, line: line)
        XCTAssertEqual(less.label, TestCopy.string("filterShowLess"), file: file, line: line)
        less.click()
        XCTAssertTrue(lastTag.waitForNonExistence(timeout: 3), file: file, line: line)
    }

    @MainActor
    func test_tagSection_existsInSidebar() throws {
        // V6.145: 1 张测试图先 import 进来
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")

        // Native collapsible Section owns the disclosure row and its expanded
        // state/action. Query its pinned Chinese label rather than assuming a
        // custom Button child.
        let tagSection = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", TestCopy.string("inspectorLabelTags")))
            .firstMatch
        XCTAssertTrue(tagSection.waitForExistence(timeout: 3),
                      "Sidebar should expose the tags section")
    }

    @MainActor
    func test_tagOverviewToolbarSearchAndNavigation() throws {
        // A preceding short-window scenario can leave the disclosure row
        // below the viewport. Exercise that case even when run in isolation.
        app.terminate()
        app.launchArguments.append("-uitest-short-window")
        app.launch()
        let sidebar = app.scrollViews.containing(.button, identifier: "sidebar-allAlbums").firstMatch
        func clickRow(_ row: XCUIElement, line: UInt = #line) {
            XCTAssertTrue(row.waitForExistence(timeout: 5), line: line)
            for delta in [CGFloat(500), -500] where !row.isHittable {
                sidebar.scroll(byDeltaX: 0, deltaY: delta)
            }
            XCTAssertTrue(row.isHittable, "Sidebar row should be reachable by scrolling", line: line)
            row.click()
        }
        let section = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", TestCopy.string("inspectorLabelTags"))).firstMatch
        XCTAssertTrue(section.waitForExistence(timeout: 5))
        let allTags = app.descendants(matching: .any)["sidebar-allTags"]
        if !allTags.exists { clickRow(section) }
        XCTAssertTrue(allTags.waitForExistence(timeout: 3))
        clickRow(allTags)
        XCTAssertTrue(app.descendants(matching: .any)["tagOverviewEmpty"].waitForExistence(timeout: 5))
        captureDesignWindow("tags")
        let container = app.descendants(matching: .any)["tagOverview"]
        XCTAssertTrue(container.waitForExistence(timeout: 3))
        let emptyBounds = app.descendants(matching: .any).matching(identifier: "tagOverviewEmpty")
            .allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        XCTAssertEqual(emptyBounds.midY, container.frame.midY, accuracy: 50,
                       "The tag empty state should be centered in the content area")
        XCTAssertTrue(app.buttons["tagOverviewCreate"].waitForExistence(timeout: 3))
        app.buttons["tagOverviewCreate"].click()
        let name = app.textFields[TestCopy.string("tagNamePlaceholder")]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.typeText("SampleTag")
        name.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "SampleTag")
        ).firstMatch.waitForExistence(timeout: 5))
        clickRow(allTags)
        XCTAssertTrue(app.buttons["tagOverviewCreate"].waitForExistence(timeout: 3))
        let tagCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "tagCard-")).firstMatch
        XCTAssertTrue(tagCard.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(tagCard.frame.width, 150, "Reserve room for the name, icon and count")
        captureDesignWindow("tag-content")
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

        clickRow(app.descendants(matching: .any)["sidebar-allPhotos"])
        XCTAssertTrue(app.descendants(matching: .any)["libraryToolbarViewMode"].waitForExistence(timeout: 3))
        clickRow(allTags)
        XCTAssertTrue(searchButton.waitForExistence(timeout: 3))
        searchButton.click()
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        XCTAssertEqual(search.value as? String, "unmatched", "The search query should remain shared across pages")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 3))
        app.buttons[TestCopy.string("clearSearch")].firstMatch.click()
        XCTAssertTrue(tagCard.waitForExistence(timeout: 4))
    }

    @MainActor
    func test_newTagFileMenu_opensCreateAlert() throws {
        let fileMenu = app.menuBars.menuBarItems[TestSystemCopy.fileMenu.text]
        XCTAssertTrue(fileMenu.waitForExistence(timeout: 3))
        fileMenu.click()

        let newTagItem = app.menuItems[TestCopy.string("newTag") + "…"]
        XCTAssertTrue(newTagItem.waitForExistence(timeout: 3),
                      "Keyboard and VoiceOver users should have a persistent New Tag entry")
        newTagItem.click()

        let dialogTitle = app.staticTexts[TestCopy.string("newTag")]
        XCTAssertTrue(dialogTitle.waitForExistence(timeout: 3),
                      "The persistent New Tag entry should route to the existing create form")
        XCTAssertTrue(app.textFields[TestCopy.string("tagNamePlaceholder")].waitForExistence(timeout: 1),
                      "The New Tag form should expose its name field")
        captureDesignWindow("create-tag")
    }
}
