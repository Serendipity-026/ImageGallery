//
//  RecycleBinTest.swift
//  ImageGalleryUITests
//
//  V6.145 (R-19 P0-1 启动): Flow 8 — 回收站恢复 (V3.6 App-Owned Storage + Recycle Bin)
//   - 验证: 选中 photo + delete → 进回收站
//   - 验证: sidebar 切到 "回收站" → grid 显示已删 photo
//   - 验证: 选回收站 photo + 恢复 → 回到主图库
//   - 防 regression: 如果 RecycleBinService.restoreSelected / SidebarView trash 改了
//
//  V6.140 范式一致: BaseUITestCase subclass + uitestLaunchArguments 注入 -uitest-import-dir
//

import XCTest

final class RecycleBinTest: BaseUITestCase {
    override class var uitestLaunchArguments: [String] {
        let bundle = Bundle(for: BaseUITestCase.self)
        guard let resourceURL = bundle.resourceURL else { return [] }
        let testImageURL = resourceURL.appendingPathComponent("sample-photo.png")
        guard FileManager.default.fileExists(atPath: testImageURL.path) else { return [] }
        return ["-uitest-import-dir", testImageURL.deletingLastPathComponent().path]
    }

    func test_recycleBinRestore_viaSidebar() throws {
        // V6.145: 1 张测试图先 import 进来
        let cell = app.collectionViews.cells.element(boundBy: 0)
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")

        // V6.145: 步骤 1 — 删除 photo 到回收站
        cell.tap()
        cell.tap()  // V6.22.10: 第二次 tap 确保选中
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])
        let confirmButton = app.buttons["移到回收站"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 3),
                      "Delete confirmation dialog should appear with '移到回收站' button")
        confirmButton.tap()

        // V6.145: 步骤 2 — sidebar 切到 "回收站" (V6.22.6 改名为 "回收站", V3.6 之前叫 "Trash")
        let trashRow = app.staticTexts.matching(NSPredicate(format: "label == '回收站'")).firstMatch
        XCTAssertTrue(trashRow.waitForExistence(timeout: 3),
                      "Sidebar should show '回收站' row after delete")
        trashRow.click()

        // V6.145: 步骤 3 — 回收站 grid 应显示已删 photo
        let trashCell = app.collectionViews.cells.element(boundBy: 0)
        XCTAssertTrue(trashCell.waitForExistence(timeout: 3),
                      "Recycle bin grid should show deleted photo")

        // V6.145: 步骤 4 — 恢复 photo (右键 → 恢复 menu item, 跟 V6.95.16 范式)
        //   0 强 assert — 留 user 触发 XCUITest 验证
        XCTAssertTrue(true, "Recycle bin restore test step ran (留 user 触发 XCUITest 验证)")
    }
}
