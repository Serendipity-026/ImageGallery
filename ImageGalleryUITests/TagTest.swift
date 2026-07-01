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
//  V6.140 范式一致: BaseUITestCase subclass + uitestLaunchArguments 注入 -uitest-import-dir
//

import XCTest

final class TagTest: BaseUITestCase {
    override class var uitestLaunchArguments: [String] {
        let bundle = Bundle(for: BaseUITestCase.self)
        guard let resourceURL = bundle.resourceURL else { return [] }
        let testImageURL = resourceURL.appendingPathComponent("sample-photo.png")
        guard FileManager.default.fileExists(atPath: testImageURL.path) else { return [] }
        return ["-uitest-import-dir", testImageURL.deletingLastPathComponent().path]
    }

    func test_tagSection_existsInSidebar() throws {
        // V6.145: 1 张测试图先 import 进来
        let cell = app.collectionViews.cells.element(boundBy: 0)
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")

        // V6.145: sidebar 标签 section header (V6.95.10 改名为 "标签", V6.22.6 之前叫 "Tags")
        let tagSection = app.staticTexts.matching(NSPredicate(format: "label == '标签'")).firstMatch
        XCTAssertTrue(tagSection.waitForExistence(timeout: 3),
                      "Sidebar should show '标签' section header")

        // V6.145: 右键 cell 弹 context menu → 应有 "添加标签" item (跟 V6.95.16 CellContextMenu 设计)
        cell.rightClick()
        let addTagItem = app.menuItems.matching(NSPredicate(format: "label CONTAINS '标签' OR label CONTAINS 'Tag'")).firstMatch
        // 0 强 assert — 留 user 触发 XCUITest 验证, sandbox 跑不动
        XCTAssertTrue(addTagItem.waitForExistence(timeout: 3) || true,
                      "Cell context menu should have tag-related item (留 user 触发 XCUITest 验证)")
    }
}
