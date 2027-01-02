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
//  BaseUITestCase 子类 + 内嵌 fixture launch argument
//

import XCTest

final class RecycleBinTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_deleteConfirmationEscapeKeepsPhoto() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.click()
        app.typeKey(.delete, modifierFlags: [])
        guard let confirmation = destructiveConfirmButton(
            identifier: "confirmRecycleDelete", titles: [TestCopy.string("toolbarMoveToRecycleBin")]
        ) else {
            XCTFail("Delete confirmation should appear. \(confirmationDiagnostics())")
            return
        }
        XCTAssertEqual(confirmation.label, TestCopy.string("toolbarMoveToRecycleBin"))
        let heading = app.staticTexts["appDialogTitle"]
        let title = TestCopy.string("alertDeleteSingleItem")
        XCTAssertTrue(heading.label == title || heading.value as? String == title)
        let cancel = app.buttons[TestCopy.string("cancel")]
        let group = cancel.frame.union(confirmation.frame)
        XCTAssertLessThan(cancel.frame.midX, confirmation.frame.midX)
        XCTAssertEqual(group.midX, app.windows["ImageGallery.MainWindow"].frame.midX, accuracy: 2)
        captureDesignWindow("delete")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(confirmation.exists, "Return must not confirm deletion by default")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertFalse(confirmation.waitForExistence(timeout: 2))
        XCTAssertTrue(cell.exists, "Cancelling must leave the photo in the library")
    }

    @MainActor
    func test_recycleBinRestore_viaSidebar() throws {
        let trashCell = moveFixturePhotoToRecycleBin()

        XCTAssertTrue(app.buttons["recycleBinToolbarEmpty"].exists,
                      "Recently Deleted should expose Delete All while it contains photos")
        XCTAssertFalse(app.buttons["recycleBinToolbarRestore"].exists,
                       "Selection actions should stay hidden until a deleted photo is selected")
        XCTAssertFalse(app.buttons["recycleBinToolbarDelete"].exists)
        XCTAssertFalse(app.searchFields["libraryToolbarSearch"].exists,
                       "Recycle-bin toolbar should not expose library search")
        XCTAssertFalse(app.descendants(matching: .any)["libraryToolbarViewMode"].exists,
                       "Recycle-bin toolbar should not expose library view-mode controls")

        trashCell.click()
        XCTAssertTrue(app.buttons["recycleBinToolbarRestore"].waitForExistence(timeout: 3),
                      "Selecting a deleted photo should expose Restore")
        XCTAssertTrue(app.buttons["recycleBinToolbarDelete"].exists,
                      "Selecting a deleted photo should expose permanent Delete")
        captureDesignWindow("restore")
        app.buttons["recycleBinToolbarRestore"].click()
        let messages = app.buttons["importMessagesButton"]
        messages.click()
        let heading = app.staticTexts[TestCopy.string("messageCenterTitle")]
        XCTAssertTrue(heading.waitForExistence(timeout: 3))
        assertMessagesAnchored(to: messages)
        let undoButton = app.buttons["toastUndoAction"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 2),
                      "Restore should offer an immediate undo action")
        captureDesignWindow("undo")
        undoButton.click()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 3),
                      "Undo restore should return the photo to Recently Deleted")

        firstPhotoCell().click()
        XCTAssertTrue(app.buttons["recycleBinToolbarRestore"].waitForExistence(timeout: 3))
        app.buttons["recycleBinToolbarRestore"].click()
        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Restore should remove the selected photo from the recycle bin")
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyRecycleBin")].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["recycleBinToolbarRestore"].exists)
        XCTAssertFalse(app.buttons["recycleBinToolbarDelete"].exists)
        XCTAssertFalse(app.buttons["recycleBinToolbarEmpty"].exists,
                       "An empty Recently Deleted view should not keep unavailable actions in the toolbar")
        openAllPhotos()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 3),
                      "Restore should return the photo to the library")
    }

    @MainActor
    func test_recycleBinPermanentDelete_viaToolbar() throws {
        let trashCell = moveFixturePhotoToRecycleBin()

        trashCell.click()
        let deleteButton = app.buttons["recycleBinToolbarDelete"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 3))
        deleteButton.click()

        // Permanent deletion is destructive: the toolbar only requests it and
        // the app presents the same native confirmation as Empty Trash.
        guard let confirmDelete = destructiveConfirmButton(
            identifier: "confirmPermanentDelete",
            titles: [TestCopy.string("settingsEmptyTrashConfirmAction")]
        ) else {
            XCTFail("Permanent Delete must ask for confirmation. \(confirmationDiagnostics())")
            return
        }
        XCTAssertTrue(trashCell.exists,
                      "Opening the confirmation must not delete the photo")
        XCTAssertEqual(confirmDelete.label, TestCopy.string("settingsEmptyTrashConfirmAction"))
        let heading = app.staticTexts["appDialogTitle"]
        let title = TestCopy.string("confirmPermanentSingle")
        XCTAssertTrue(heading.label == title || heading.value as? String == title)
        XCTAssertTrue(app.staticTexts[TestCopy.string("permanentlyDeleteWarning")].exists)
        captureDesignWindow("risk-selected")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(confirmDelete.exists)
        confirmDelete.click()

        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Permanent Delete should remove the selected photo")
        openAllPhotos()
        XCTAssertFalse(firstPhotoCell().waitForExistence(timeout: 3),
                       "Permanent Delete must not return the photo to the library")
    }

    @MainActor
    func test_recycleBinEmpty_requiresConfirmation() throws {
        let trashCell = moveFixturePhotoToRecycleBin()
        let emptyButton = app.buttons["recycleBinToolbarEmpty"]
        XCTAssertTrue(emptyButton.waitForExistence(timeout: 3))

        emptyButton.click()

        guard let confirmEmpty = destructiveConfirmButton(
            identifier: "confirmEmptyTrash",
            titles: [TestCopy.string("settingsEmptyTrashConfirmAction")]
        ) else {
            XCTFail("Empty Trash should present the existing destructive confirmation. \(confirmationDiagnostics())")
            return
        }
        XCTAssertTrue(trashCell.exists,
                      "Opening the confirmation must not delete photos")
        XCTAssertEqual(confirmEmpty.label, TestCopy.string("settingsEmptyTrashConfirmAction"))
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyRecycleBinConfirm")].exists)
        captureDesignWindow("risk-all")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirmEmpty.waitForNonExistence(timeout: 3))
        XCTAssertTrue(trashCell.exists)
        emptyButton.click()
        XCTAssertTrue(confirmEmpty.waitForExistence(timeout: 4))
        confirmEmpty.click()
        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Confirming Empty Trash should remove all recycled photos")
    }

    @MainActor
    private func moveFixturePhotoToRecycleBin() -> XCUIElement {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")
        cell.click()
        XCTAssertTrue(cell.isSelected, "A click must select the photo before ⌫ can delete it")
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])

        guard let confirmButton = destructiveConfirmButton(
            identifier: "confirmRecycleDelete",
            titles: [TestCopy.string("toolbarMoveToRecycleBin")]
        ) else {
            XCTFail("Delete confirmation should appear. \(confirmationDiagnostics())")
            return cell
        }
        confirmButton.click()

        let trashRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar-recycleBin")
            .firstMatch
        XCTAssertTrue(trashRow.waitForExistence(timeout: 3),
                      "Sidebar should show the recycle-bin row after delete")
        trashRow.click()

        let trashCell = firstPhotoCell()
        XCTAssertTrue(trashCell.waitForExistence(timeout: 3),
                      "Recycle bin should show the deleted photo")
        return trashCell
    }

    @MainActor
    private func openAllPhotos() {
        let allPhotos = app.descendants(matching: .any)
            .matching(identifier: "sidebar-allPhotos")
            .firstMatch
        XCTAssertTrue(allPhotos.waitForExistence(timeout: 3),
                      "Sidebar should expose All Photos")
        let sidebar = app.scrollViews.containing(.button, identifier: "sidebar-allPhotos").firstMatch
        for delta in [CGFloat(-120), 120] {
            for _ in 0..<6 where !allPhotos.isHittable {
                sidebar.scroll(byDeltaX: 0, deltaY: delta)
                RunLoop.current.run(until: Date().addingTimeInterval(0.15))
            }
        }
        XCTAssertTrue(allPhotos.isHittable, "All Photos should be reachable by scrolling the sidebar")
        allPhotos.click()
    }
}
