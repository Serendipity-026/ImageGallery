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

final class ImportTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    /// Mirrors `NativePhotoCellAccessibilityMetadata` for an unrated photo
    /// with no color label.
    @MainActor
    private func photoCellAccessibilityValue(selected: Bool) -> String {
        let state = selected
            ? TestCopy.string("accessibilitySelected")
            : TestCopy.string("accessibilityUnselected")
        return [state, TestCopy.string("detailNoRating"), TestCopy.string("colorLabelNone")]
            .joined(separator: "，")
    }

    @MainActor
    func test_selectionToolbarMenuFollowsSelectionAvailability() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let menu = app.menuButtons["libraryToolbarSelectionActions"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertFalse(menu.isEnabled)
        cell.click()
        XCTAssertTrue(menu.isEnabled)
    }


    @MainActor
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
        XCTAssertEqual(cell.value as? String, photoCellAccessibilityValue(selected: false),
                       "The photo AX group should expose selection and rating state")
        cell.click()
        XCTAssertTrue(cell.isSelected,
                      "Selecting a photo should update the native AX selected attribute")
        XCTAssertEqual(cell.value as? String, photoCellAccessibilityValue(selected: true),
                       "The AX value should refresh when selection changes")
    }

    @MainActor
    func test_listContextMenuOpensFromEmptyPartOfPhotoColumn() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let viewMode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        viewMode.click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let row = app.outlines[TestCopy.string("a11yPhotoList")].descendants(matching: .outlineRow).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        captureDesignWindow("type-list")
        // The filename occupies the left edge; this point is empty space in
        // the same wide photo column, rather than another metadata column.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.5)).rightClick()
        XCTAssertTrue(app.menuItems[TestCopy.string("colorLabel")].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func test_importMessageCanBeOpenedAndCleared() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let button = app.buttons["importMessagesButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.click()
        let heading = app.staticTexts[TestCopy.string("messageCenterTitle")]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        assertMessagesAnchored(to: button)
        let panel = app.descendants(matching: .any)["messageCenterSurface"]
        XCTAssertFalse(panel.staticTexts[TestCopy.string("messageCurrentStatus")].exists)
        let toggle = panel.disclosureTriangles["importResultDetails"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        XCTAssertTrue((toggle.label + (toggle.value as? String ?? "")).contains(TestCopy.format("messageImportedMaterials", 1)))
        XCTAssertFalse(panel.buttons["importMessageRemove"].exists)
        toggle.click()
        XCTAssertTrue(panel.staticTexts["import-fixture.png"].waitForExistence(timeout: 3))
        let shot = XCTAttachment(screenshot: panel.screenshot())
        shot.name = "design-safety-import"
        shot.lifetime = .keepAlways
        add(shot)
        toggle.click()
        app.buttons[TestCopy.string("messageClearHistory")].click()
        XCTAssertTrue(app.staticTexts[TestCopy.string("messageHistoryEmpty")].waitForExistence(timeout: 3))
        XCTAssertFalse(panel.buttons[TestCopy.string("messageClearHistory")].exists)
        XCTAssertFalse(panel.staticTexts[TestCopy.string("messageImportHistory")].exists)
        let empty = XCTAttachment(screenshot: panel.screenshot())
        empty.name = "design-panel-empty"
        empty.lifetime = .keepAlways
        add(empty)
        app.buttons["messageCenterClose"].click()
        XCTAssertTrue(heading.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_importCompletionDoesNotShowABottomResultBanner() throws {
        let inbox = app.descendants(matching: .any)["importInboxBanner"]
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        XCTAssertFalse(inbox.exists,
                       "A successful import should refresh the grid without adding a bottom result banner")
    }

    @MainActor
    func test_photoContextMenuExposesSharedActionsAndFavoriteState() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        // AppKit presents a contextual menu at the window level, not as a
        // descendant of the originating collection cell. Scope to the window
        // so menu-bar commands with identical titles cannot become ambiguous.
        let contextMenuItems = app.windows["ImageGallery.MainWindow"].menuItems
        if !contextMenuItems[TestCopy.string("contextMenuOpen")].waitForExistence(timeout: 2) {
            // A macOS context-menu event can occasionally be dropped while the
            // app is still settling after fixture import. Retry the user action
            // once before checking the active application's popup menu again.
            app.typeKey(.escape, modifierFlags: [])
            cell.click()
            cell.rightClick()
        }
        let expectedTitles = [TestCopy.string("contextMenuOpen"), TestCopy.string("inspectorLabelRating"), TestCopy.string("contextMenuRotateSubmenu"), TestCopy.string("a11yToolbarShare"), TestCopy.string("addToAlbum"), TestCopy.string("contextMenuShowInfo"), TestCopy.string("revealInFinder"), TestCopy.string("a11yToolbarDelete")]
        for title in expectedTitles {
            XCTAssertTrue(
                contextMenuItems[title].waitForExistence(timeout: 2),
                "Context menu should expose \(title)"
            )
        }

        XCTAssertFalse(contextMenuItems["收藏"].exists)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertFalse(app.descendants(matching: .any)["sidebar-favorites"].exists)
    }

    @MainActor
    func test_batchCaptureDateEditorIsAvailableFromPhotoContextMenu() throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "Cell should appear after fixture import")

        cell.rightClick()
        let adjustDate = app.windows["ImageGallery.MainWindow"].menuItems[TestCopy.string("adjustCaptureDate")]
        XCTAssertTrue(adjustDate.waitForExistence(timeout: 3))
        adjustDate.click()

        let editor = app.descendants(matching: .any)["batchCaptureDateEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        let apply = app.buttons["applyBatchCaptureDate"]
        XCTAssertTrue(apply.waitForExistence(timeout: 3))
        captureDesignWindow("date")
        apply.click()
        XCTAssertFalse(apply.waitForExistence(timeout: 2))
    }

    @MainActor
    func test_photoRenameDialogSupportsKeyboardConfirmation() throws {
        renameFixture("Renamed fixture", captureDialog: true)
    }

    @MainActor
    func test_longFilenameKeepsMessageActionsReachable() throws {
        let name = "Archive-2026-December-collection-architecture-observations-annotated-final-018"
        renameFixture(name, captureDialog: false)
        let cell = firstPhotoCell()
        XCTAssertEqual(cell.label, name + ".png")
        cell.click()
        app.typeKey(.delete, modifierFlags: [])
        let confirm = try XCTUnwrap(destructiveConfirmButton(
            identifier: "confirmRecycleDelete", titles: [TestCopy.string("toolbarMoveToRecycleBin")]
        ))
        confirm.click()
        XCTAssertTrue(cell.waitForNonExistence(timeout: 4))
        app.buttons["importMessagesButton"].click()
        let panel = app.descendants(matching: .any)["messageCenterSurface"]
        let filename = panel.staticTexts[name + ".png"]
        XCTAssertTrue(filename.waitForExistence(timeout: 4))
        let undo = panel.buttons["toastUndoAction"]
        XCTAssertTrue(undo.isHittable)
        XCTAssertLessThanOrEqual(filename.frame.maxX, panel.frame.maxX)
        let shot = XCTAttachment(screenshot: panel.screenshot())
        shot.name = "design-safety-long-name"
        shot.lifetime = .keepAlways
        add(shot)
        undo.click()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 5))
        XCTAssertEqual(firstPhotoCell().label, name + ".png")
    }

    @MainActor
    private func renameFixture(_ name: String, captureDialog: Bool) {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.rightClick()
        let rename = app.windows["ImageGallery.MainWindow"].menuItems[TestCopy.string("folderRename")]
        XCTAssertTrue(rename.waitForExistence(timeout: 3))
        rename.click()
        let field = app.sheets.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(name)
        if captureDialog { captureDesignWindow("rename-one") }
        field.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 3))
        XCTAssertTrue(firstPhotoCell().exists)
    }
}

final class FailedImportRecoveryUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (Data("invalid image".utf8), "png") }
    @MainActor
    override class var uiTestIncludesMixedImage: Bool { true }

    @MainActor
    func test_reselectFilesAfterPartialFailure() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let messages = app.buttons["importMessagesButton"]
        messages.click()
        let summary = app.disclosureTriangles["importFailureDetails"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        let text = summary.label + (summary.value as? String ?? "")
        XCTAssertTrue(text.contains(TestCopy.format("messageImportedMaterials", 1)) && text.contains(TestCopy.format("messageFailedMaterials", 1)), text)
        let details = app.descendants(matching: .any)["messageCenterSurface"]
        let toggle = details.disclosureTriangles["importFailureDetails"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 4), details.debugDescription)
        toggle.click()
        let select = app.buttons["importMessageSelectFiles"]
        XCTAssertTrue(select.waitForExistence(timeout: 4), details.debugDescription)
        XCTAssertTrue(details.staticTexts["import-fixture.png"].exists)
        XCTAssertFalse(app.buttons["importMessageRetry"].exists)
        let shot = XCTAttachment(screenshot: details.screenshot())
        shot.name = "design-risk-import"
        shot.lifetime = .keepAlways
        add(shot)
        select.click()
        let cancel = app.buttons[TestCopy.string("cancel")].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 4))
        XCTAssertEqual(photoCellCount(), 1)
        messages.click()
        XCTAssertTrue(summary.waitForExistence(timeout: 4))
        XCTAssertEqual(app.disclosureTriangles.matching(identifier: "importFailureDetails").count, 1)
    }
}
