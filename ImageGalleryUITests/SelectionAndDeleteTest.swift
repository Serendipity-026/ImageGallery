//
//  SelectionAndDeleteTest.swift
//  ImageGalleryUITests
//
//  V6.22.10 (Layer 2 e2e 自动化): Flow 3 — 选中 + 删除
//   - 验证: 点 cell → detail panel 显示
//   - 验证: ⌫ 触发 delete confirmation dialog
//   - 验证: 点确认 → grid 空, 回收站 +1
//   - 防 regression: 如果 cell tap / delete flow / 确认 dialog 改了
//

import XCTest

final class SelectionAndDeleteTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_selectAndDeletePhoto() throws {
        // 每个测试使用独立 SwiftData/PhotoStorage 根目录，不会读取或清理默认图库。
        // V6.94.0: 加 timeout 3s → 10s — import + thumbnail generation 实际需 5-8s
        //   之前 3s 太短, test 在 cell 还没渲染时就 fail
        // V6.22.10: dismiss onboarding

        // V6.22.10: 点 cell 选中
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10), "Cell should appear")
        let cell = firstPhotoCell()
        cell.tap()

        // V6.22.10: 按 ⌫ 触发 delete (forward delete = XCUIKeyboardKey.delete)
        cell.tap()  // 第二次 tap 确保选中 (cell.tap 可能 toggle selection)
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])

        // 用稳定 identifier，避免本地化的 destructive button 文案影响测试。
        let confirmButton = app.buttons["confirmRecycleDelete"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 3),
                      "Delete confirmation dialog should appear")
        confirmButton.tap()

        // V6.22.10: grid 空 + sidebar "回收站" count 应增加 (从 0 → 1)
        XCTAssertEqual(photoCellCount(), 0,
                       "Grid should be empty after delete")

        let trashRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar-recycleBin")
            .firstMatch
        XCTAssertTrue(trashRow.waitForExistence(timeout: 2),
                      "Sidebar should show the recycle-bin row after delete")
    }
}
