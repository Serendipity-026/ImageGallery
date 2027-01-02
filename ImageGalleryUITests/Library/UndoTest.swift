//
//  UndoTest.swift
//  ImageGalleryUITests
//
//  Layer 2 e2e: delete 后通过界面提供的撤销入口恢复照片。
//  自定义 undo stack 的状态迁移由 ContentViewModelRecycleBinTests 覆盖；
//  此处验证用户可见的 toast action 与网格更新是否连通。
//

import XCTest

final class UndoTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_undoAfterDelete() throws {
        // 每个测试使用独立 SwiftData/PhotoStorage 根目录，不会读取或清理默认图库。
        // V6.94.0: 加 timeout 3s → 10s — import + thumbnail generation 实际需 5-8s
        //   之前 3s 太短, test 在 cell 还没渲染时就 fail
        // V6.22.10: dismiss onboarding

        // V6.22.10: 选中 + delete
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10), "Cell should appear")
        let cell = firstPhotoCell()
        cell.click()
        XCTAssertTrue(cell.isSelected, "A click must select the photo before ⌫ can delete it")
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])

        guard let confirmButton = destructiveConfirmButton(
            identifier: "confirmRecycleDelete",
            titles: [TestCopy.string("toolbarMoveToRecycleBin")]
        ) else {
            XCTFail("Delete confirmation should appear. \(confirmationDiagnostics())")
            return
        }
        confirmButton.click()

        // V6.22.10: 验证 grid 空 (delete 成功)
        XCTAssertEqual(photoCellCount(), 0, "Grid empty after delete")

        XCTAssertFalse(app.buttons["toastUndoAction"].exists, "Undo feedback should not cover the content area")
        // Undo must still be available if the user opens Messages after the
        // former five-second feedback timeout.
        RunLoop.current.run(until: Date().addingTimeInterval(6))
        app.buttons["importMessagesButton"].click()
        let undoButton = app.buttons["toastUndoAction"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 3), "Undo action should be offered after delete")
        let clearHistory = app.buttons[TestCopy.string("messageClearHistory")]
        XCTAssertTrue(clearHistory.waitForExistence(timeout: 3))
        if clearHistory.isEnabled { clearHistory.click() }
        XCTAssertTrue(undoButton.exists, "Clearing import history must not remove the current undo action")
        undoButton.click()

        // Photo should be restored and the grid should render its cell again.
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10),
                      "Photo should be restored after undo")
        XCTAssertEqual(photoCellCount(), 1, "Grid should have 1 cell after undo")
    }
}
