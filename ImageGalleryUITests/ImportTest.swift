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

    func test_importResultOffersADirectPathToOrganizing() throws {
        let inbox = app.descendants(matching: .any)["importInboxBanner"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 10),
                      "A completed fixture import should leave a durable result in the Library context")

        let continueOrganizing = app.buttons["importInboxContinueOrganizing"]
        XCTAssertTrue(continueOrganizing.waitForExistence(timeout: 3),
                      "Successful imports should offer the next safe action: organize the new photos")
        continueOrganizing.click()

        let triageWorkspace = app.descendants(matching: .any)["triageWorkspaceHeader"]
        XCTAssertTrue(triageWorkspace.waitForExistence(timeout: 3),
                      "Continue organizing should enter the existing unfiled workspace")
        XCTAssertTrue(inbox.waitForNonExistence(timeout: 3),
                      "The import result should not compete with the triage workspace")

        let attachment = XCTAttachment(screenshot: app.windows["ImageGallery.MainWindow"].screenshot())
        attachment.name = "import-result-continue-organizing"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func test_photoContextMenuExposesSharedActionsAndFavoriteState() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        // AppKit presents a contextual menu at the window level, not as a
        // descendant of the originating collection cell. Scope to the window
        // so menu-bar commands with identical titles cannot become ambiguous.
        let contextMenuItems = app.windows["ImageGallery.MainWindow"].menuItems
        if !contextMenuItems["打开"].waitForExistence(timeout: 2) {
            // A macOS context-menu event can occasionally be dropped while the
            // app is still settling after fixture import. Retry the user action
            // once before checking the active application's popup menu again.
            app.typeKey(.escape, modifierFlags: [])
            cell.click()
            cell.rightClick()
        }
        let expectedTitles = ["打开", "收藏", "评分", "旋转", "分享", "加入相簿", "显示信息", "在 Finder 中显示", "删除"]
        for title in expectedTitles {
            XCTAssertTrue(
                contextMenuItems[title].waitForExistence(timeout: 2),
                "Context menu should expose \(title)"
            )
        }

        contextMenuItems["收藏"].click()
        let favorited = NSPredicate(format: "value CONTAINS '已收藏' AND value CONTAINS '未评分'")
        expectation(for: favorited, evaluatedWith: cell)
        waitForExpectations(timeout: 3)

        let favoritesSidebar = app.descendants(matching: .any)["sidebar-favorites"]
        XCTAssertTrue(favoritesSidebar.waitForExistence(timeout: 3),
                      "Sidebar should expose an independent Favorites collection")
        favoritesSidebar.click()
        XCTAssertTrue(cell.waitForExistence(timeout: 3),
                      "A favorited but unrated photo should remain visible in Favorites")

        cell.rightClick()
        XCTAssertTrue(contextMenuItems["取消收藏"].waitForExistence(timeout: 3),
                      "Favorite action should become Unfavorite without changing the rating")
        app.typeKey(.escape, modifierFlags: [])
    }

    func test_imageMenuReflectsTheCurrentFavoriteAction() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        let contextMenuItems = app.windows["ImageGallery.MainWindow"].menuItems
        XCTAssertTrue(contextMenuItems["收藏"].waitForExistence(timeout: 3))
        contextMenuItems["收藏"].click()

        app.menuBars.menuBarItems["图像"].click()
        let unfavorite = app.menuItems["取消收藏"]
        XCTAssertTrue(unfavorite.waitForExistence(timeout: 3),
                      "The Image menu should use the same favorite state as the context menu and toolbar")
        unfavorite.click()

        let unfavorited = NSPredicate(format: "value CONTAINS '未收藏'")
        expectation(for: unfavorited, evaluatedWith: cell)
        waitForExpectations(timeout: 3)
    }

    func test_batchCaptureDateEditorIsAvailableFromPhotoContextMenu() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        let adjustDate = app.windows["ImageGallery.MainWindow"].menuItems["调整日期与时间…"]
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
