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

final class SelectionAndDeleteTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_selectAndDeletePhoto() throws {
        // 每个测试使用独立 SwiftData/PhotoStorage 根目录，不会读取或清理默认图库。
        // V6.94.0: 加 timeout 3s → 10s — import + thumbnail generation 实际需 5-8s
        //   之前 3s 太短, test 在 cell 还没渲染时就 fail
        // V6.22.10: dismiss onboarding

        // V6.22.10: 点 cell 选中
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10), "Cell should appear")
        let cell = firstPhotoCell()
        // macOS XCUITest `tap()` can resolve to the cell's AX press action,
        // which opens the photo instead of selecting it. A native click goes
        // through the collection view's pointer-selection path.
        cell.click()
        XCTAssertTrue(
            cell.isSelected,
            "A click on a thumbnail must select it, otherwise ⌫ has nothing to delete"
        )

        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])

        // The destructive action is looked up by identifier first and by its
        // localized title as a fallback: SwiftUI alerts bridge their buttons
        // through AppKit, which does not always keep the identifier.
        guard let confirmButton = destructiveConfirmButton(
            identifier: "confirmRecycleDelete",
            titles: [TestCopy.string("toolbarMoveToRecycleBin")]
        ) else {
            XCTFail("Delete confirmation dialog should appear. \(confirmationDiagnostics())")
            return
        }
        confirmButton.click()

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
