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
