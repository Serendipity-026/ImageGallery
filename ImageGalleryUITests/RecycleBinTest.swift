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

final class RecycleBinTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_recycleBinRestore_viaSidebar() throws {
        let trashCell = moveFixturePhotoToRecycleBin()

        XCTAssertTrue(app.buttons["recycleBinToolbarRestore"].waitForExistence(timeout: 3),
                      "Recycle-bin toolbar should expose Restore")
        XCTAssertTrue(app.buttons["recycleBinToolbarDelete"].exists,
                      "Recycle-bin toolbar should expose permanent Delete")
        XCTAssertTrue(app.buttons["recycleBinToolbarEmpty"].exists,
                      "Recycle-bin toolbar should expose Empty Trash")
        XCTAssertFalse(app.searchFields["libraryToolbarSearch"].exists,
                       "Recycle-bin toolbar should not expose library search")
        XCTAssertFalse(app.descendants(matching: .any)["libraryToolbarViewMode"].exists,
                       "Recycle-bin toolbar should not expose library view-mode controls")

        trashCell.click()
        app.buttons["recycleBinToolbarRestore"].click()
        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Restore should remove the selected photo from the recycle bin")
        openAllPhotos()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 3),
                      "Restore should return the photo to the library")
    }

    func test_recycleBinPermanentDelete_viaToolbar() throws {
        let trashCell = moveFixturePhotoToRecycleBin()

        trashCell.click()
        let deleteButton = app.buttons["recycleBinToolbarDelete"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 3))
        deleteButton.click()

        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Permanent Delete should remove the selected photo")
        openAllPhotos()
        XCTAssertFalse(firstPhotoCell().waitForExistence(timeout: 3),
                       "Permanent Delete must not return the photo to the library")
    }

    func test_recycleBinEmpty_requiresConfirmation() throws {
        let trashCell = moveFixturePhotoToRecycleBin()
        let emptyButton = app.buttons["recycleBinToolbarEmpty"]
        XCTAssertTrue(emptyButton.waitForExistence(timeout: 3))

        emptyButton.click()

        let confirmEmpty = app.buttons["confirmEmptyTrash"]
        XCTAssertTrue(confirmEmpty.waitForExistence(timeout: 3),
                      "Empty Trash should present the existing destructive confirmation")
        XCTAssertTrue(trashCell.exists,
                      "Opening the confirmation must not delete photos")
        confirmEmpty.click()
        XCTAssertFalse(trashCell.waitForExistence(timeout: 3),
                       "Confirming Empty Trash should remove all recycled photos")
    }

    private func moveFixturePhotoToRecycleBin() -> XCUIElement {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")
        cell.tap()
        cell.tap()
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])

        let confirmButton = app.buttons["confirmRecycleDelete"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 3),
                      "Delete confirmation should appear")
        confirmButton.tap()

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

    private func openAllPhotos() {
        let allPhotos = app.descendants(matching: .any)
            .matching(identifier: "sidebar-allPhotos")
            .firstMatch
        XCTAssertTrue(allPhotos.waitForExistence(timeout: 3),
                      "Sidebar should expose All Photos")
        allPhotos.click()
    }
}
