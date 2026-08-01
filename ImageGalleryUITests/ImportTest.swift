//
//  ImportTest.swift
//  ImageGalleryUITests
//
//  V6.22.10 (Layer 2 e2e 自动化): Flow 2 — 导入照片 (launch arg bypass NSOpenPanel)
//   - 验证: 内嵌 fixture launch argument 触发 import flow
//   - 验证: 1 张测试图 → grid 出现 1 个 thumbnail cell
//   - 防 regression: 如果 ContentViewModel.startImport launch arg 解析改了 / import 流程断了
//

import XCTest

final class ImportTest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

    func test_importPhotoViaLaunchArg() throws {
        // 每个测试使用独立 SwiftData/PhotoStorage 根目录，不会读取或清理默认图库。
        // V6.94.0: 加 timeout 3s → 10s — import + thumbnail generation 实际需 5-8s
        //   (ImageImporter.importPhotos 同步 + ThumbnailCache warmup)
        //   之前 3s 太短, test 在 cell 还没渲染时就 fail
        // V6.22.10: dismiss onboarding + import 1 photo
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10),
                      "Cell should appear after import + thumbnail warmup")
        XCTAssertEqual(photoCellCount(), 1,
                       "Grid should have exactly 1 cell after import")
        XCTAssertEqual(cell.label, "import-fixture.png",
                       "The single photo AX group should keep its filename label")
        XCTAssertEqual(cell.value as? String, "未选中，未收藏，未评分",
                       "The photo AX group should expose selection, favorite, and rating state")
        cell.click()
        XCTAssertTrue(cell.isSelected,
                      "Selecting a photo should update the native AX selected attribute")
        XCTAssertEqual(cell.value as? String, "已选中，未收藏，未评分",
                       "The AX value should refresh when selection changes")
    }

    func test_photoContextMenuExposesSharedActionsAndFavoriteState() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        let contextMenuItems = cell.menuItems
        if !contextMenuItems["打开"].waitForExistence(timeout: 2) {
            // A macOS context-menu event can occasionally be dropped while the
            // app is still settling after fixture import. Retry the user action
            // once, then keep the query scoped to the originating cell so menu
            // bar items with the same title cannot become ambiguous.
            app.typeKey(.escape, modifierFlags: [])
            cell.click()
            cell.rightClick()
        }
        let expectedTitles = Set(["打开", "收藏", "评分", "旋转", "分享", "加入相簿", "显示信息", "在 Finder 中显示", "删除"])
        let completeMenu = NSPredicate { _, _ in
            let visibleTitles = Set(contextMenuItems.allElementsBoundByIndex.map(\.title))
            return expectedTitles.isSubset(of: visibleTitles)
        }
        expectation(for: completeMenu, evaluatedWith: contextMenuItems)
        waitForExpectations(timeout: 8)

        contextMenuItems["收藏"].click()
        let favorited = NSPredicate(format: "value CONTAINS '已收藏' AND value CONTAINS '5 星'")
        expectation(for: favorited, evaluatedWith: cell)
        waitForExpectations(timeout: 3)

        cell.rightClick()
        XCTAssertTrue(cell.menuItems["取消收藏"].waitForExistence(timeout: 3),
                      "Favorite action should become Unfavorite after the shared rating update")
        app.typeKey(.escape, modifierFlags: [])
    }

    func test_batchCaptureDateEditorIsAvailableFromPhotoContextMenu() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        let adjustDate = cell.menuItems["调整日期与时间…"]
        XCTAssertTrue(adjustDate.waitForExistence(timeout: 3))
        adjustDate.click()

        let editor = app.descendants(matching: .any)["batchCaptureDateEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        let apply = app.buttons["applyBatchCaptureDate"]
        XCTAssertTrue(apply.waitForExistence(timeout: 3))
        apply.click()
        XCTAssertFalse(apply.waitForExistence(timeout: 2))
    }
}
