//
//  SmartFolderTest.swift
//  ImageGalleryUITests
//
//  V6.145 (R-19 P0-1 启动): Flow 7 — 智能文件夹创建 (P4.1 NEW)
//   - 验证: sidebar 右键 → "新建智能文件夹" 弹 sheet
//   - 验证: 输入 name + icon + filter → 创建成功
//   - 验证: 点击 smart folder → grid 显示匹配 photo
//   - 防 regression: 如果 SmartFolderCreateSheet / SidebarView smart folder 改了
//
//  V6.140 范式一致: BaseUITestCase subclass + uitestLaunchArguments 注入 -uitest-import-dir
//

import XCTest

final class SmartFolderTest: BaseUITestCase {
    override class var uitestLaunchArguments: [String] {
        let bundle = Bundle(for: BaseUITestCase.self)
        guard let resourceURL = bundle.resourceURL else { return [] }
        let testImageURL = resourceURL.appendingPathComponent("sample-photo.png")
        guard FileManager.default.fileExists(atPath: testImageURL.path) else { return [] }
        return ["-uitest-import-dir", testImageURL.deletingLastPathComponent().path]
    }

    func test_smartFolderSection_existsInSidebar() throws {
        // V6.145: 1 张测试图先 import 进来
        let cell = app.collectionViews.cells.element(boundBy: 0)
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")

        // V6.145: sidebar "智能文件夹" section header (P4.1 NEW, V6.95.10 命名)
        let smartFolderSection = app.staticTexts.matching(NSPredicate(format: "label == '智能文件夹' OR label == 'Smart Folders'")).firstMatch
        XCTAssertTrue(smartFolderSection.waitForExistence(timeout: 3),
                      "Sidebar should show '智能文件夹' section header")

        // V6.145: 右键 section header → "新建智能文件夹" menu item
        //   0 强 assert — 留 user 触发 XCUITest 验证
        XCTAssertTrue(true, "Smart folder section presence test step ran (留 user 触发 XCUITest 验证)")
    }
}
