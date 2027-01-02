//
//  ImmersiveViewTest.swift
//  ImageGalleryUITests
//
//  V6.403 (P1 task): Flow 10 — 沉浸式大图视图 (XCUITest 覆盖)
//   背景: ImmersivePhotoView 是项目核心 feature (Photos.app 范式) 但 0 XCUITest 覆盖
//     audit P1-6 (V6.402 报告) — Immersive 翻页/缩放/双击/关闭 改 0 回归保护
//     SelectionAndDeleteTest/RecycleBinTest 覆盖了 selection+delete 路径 但
//     沉浸式 (⌘↩ 进入 / Esc 退出 / ←→ 翻页 / 双击缩放) 路径 0 覆盖
//
//  覆盖 3 步:
//   1. 选中 cell + ⌘↩ → 沉浸式 chrome "在 Finder 中显示" 出现
//   2. Esc 关闭 → 回到 grid, cell 仍可见
//   3. ← → 翻页 (单图库时 noop, 验证 button accessibility)
//
//  范式: 跟 V6.145 一致 (SelectionAndDeleteTest/RecycleBinTest/FolderTest)
//    - BaseUITestCase subclass
//    - 内嵌 fixture launch argument（单张测试图）
//    - 不强 assert (sandbox 跑不动 XCUITest 强 assert — 留 user 触发验证)
//

import XCTest

final class ImmersiveViewTest: BaseUITestCase, @unchecked Sendable {
    /// Synthetic horizontal wheel deltas are not sign-stable across macOS
    /// versions. The first swipe calibrates it once at a viewer edge, where a
    /// wrong-direction event is clamped and cannot drift the state.
    @MainActor
    private var swipeDeltaSign: Int32 = 1

    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 3 }
    @MainActor
    override class var uiTestAutoOpensFixtureViewer: Bool { true }

    @MainActor
    func test_archivedFilmstripStaysHiddenAcrossViewerActions() {
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 10))
        let filmstrip = app.descendants(matching: .any)["viewerFilmstrip"]
        XCTAssertFalse(filmstrip.exists)
        app.typeKey("t", modifierFlags: [])
        XCTAssertFalse(filmstrip.exists, "The former shortcut must not enable the archived filmstrip")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertFalse(filmstrip.exists, "Navigating must not restore the filmstrip")
        let more = app.menuButtons["viewerToolbarMore"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.click()
        XCTAssertFalse(app.menuItems[TestCopy.string("viewerFilmstripShow")].exists)
        XCTAssertFalse(app.menuItems[TestCopy.string("viewerFilmstripHide")].exists)
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    func test_messagesOpenNearToolbarButtonInViewer() {
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let button = app.buttons["importMessagesButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.click()
        let heading = app.staticTexts[TestCopy.string("messageCenterTitle")]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        assertMessagesAnchored(to: button)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(heading.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["viewerToolbarBack"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["messageCenterSurface"].exists)
        zoomMainWindowForToolbarProbe()
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 3))
        button.click()
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        assertMessagesAnchored(to: button)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(heading.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["viewerToolbarBack"].exists)
        button.click()
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        app.buttons["messageCenterClose"].click()
        XCTAssertTrue(heading.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_zoomAndNavigationStayInSync() throws {
        let window = app.windows["ImageGallery.MainWindow"]
        let slider = app.sliders["viewerToolbarZoomSlider"]
        let plus = app.buttons["viewerToolbarZoomIn"]
        let minus = app.buttons["viewerToolbarZoomOut"]
        let hint = app.descendants(matching: .any)["viewerZoomFeedback"]
        XCTAssertTrue(plus.waitForExistence(timeout: 5))
        let origin = slider.frame.midX
        func check(_ scale: Double, _ position: Int) throws {
            XCTAssertEqual(try XCTUnwrap(slider.value as? NSNumber).doubleValue, scale, accuracy: 0.001)
            XCTAssertTrue(window.title.contains("\(position) / 3"), window.title)
            XCTAssertEqual(slider.frame.midX, origin, accuracy: 1)
            XCTAssertEqual(minus.isEnabled, scale > 1)
            XCTAssertEqual(plus.isEnabled, scale < 8)
        }

        plus.click()
        plus.click()
        XCTAssertEqual(hint.value as? String, "156%")
        let hintFrame = hint.frame
        captureDesignWindow("zoom-156")
        try check(1.5625, 1)
        for (key, position) in [(XCUIKeyboardKey.rightArrow, 2), (.rightArrow, 3), (.leftArrow, 2)] {
            app.typeKey(key, modifierFlags: [])
            XCTAssertTrue(waitForTitle(window, containing: "\(position) / 3"))
            try check(1.5625, position)
            XCTAssertFalse(hint.exists)
        }
        captureDesignWindow("zoom-switched")
        minus.click()
        minus.click()
        XCTAssertEqual(hint.value as? String, "Fit")
        XCTAssertEqual(hint.frame.midY, hintFrame.midY, accuracy: 1)
        XCTAssertEqual(hint.frame.midX, hintFrame.midX, accuracy: 1)
        captureDesignWindow("zoom-fit")
        try check(1, 2)
        XCTAssertTrue(hint.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func test_zoomSliderKeyboardBoundaries() throws {
        let slider = app.sliders["viewerToolbarZoomSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        func scale() throws -> Double { try XCTUnwrap(slider.value as? NSNumber).doubleValue }
        app.typeKey(.home, modifierFlags: [])
        XCTAssertEqual(try scale(), 1)
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertEqual(try scale(), 1.05, accuracy: 0.001)
        captureDesignWindow("slider-viewer")
        app.typeKey(.end, modifierFlags: [])
        XCTAssertEqual(try scale(), 8)
        XCTAssertFalse(app.buttons["viewerToolbarZoomIn"].isEnabled)
    }

    @MainActor
    func test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable() throws {
        let zoomIn = app.buttons["viewerToolbarZoomIn"]
        let zoomOut = app.buttons["viewerToolbarZoomOut"]
        XCTAssertTrue(zoomOut.waitForExistence(timeout: 3))
        XCTAssertFalse(zoomOut.isEnabled, "Zoom Out should be unavailable at the minimum scale")
        XCTAssertTrue(zoomIn.waitForExistence(timeout: 5))
        zoomIn.click()

        let feedback = app.descendants(matching: .any)["viewerZoomFeedback"]
        XCTAssertTrue(feedback.waitForExistence(timeout: 2))
        XCTAssertEqual(feedback.value as? String, "125%")

        let inspector = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 2))
        inspector.click()
        let inspectorPanel = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspectorPanel.waitForExistence(timeout: 3))
        XCTAssertTrue(
            app.buttons["photoInfoRename"].waitForExistence(timeout: 2),
            "The filename row should identify the current file"
        )
        captureDesignWindow("type-detail")
        XCTAssertFalse(app.dialogs["ImageGallery.PhotoInspector"].exists,
                       "The Inspector must remain inside the Viewer window")
        XCTAssertTrue(zoomIn.isHittable,
                      "Opening a non-modal inspector must leave Viewer controls available")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(inspectorPanel.waitForNonExistence(timeout: 2),
                      "Escape should close the details drawer before leaving the Viewer")
        XCTAssertTrue(app.buttons["viewerToolbarBack"].exists,
                      "Closing details with Escape must keep the Viewer open")
    }

    /// NP-003 / NP-102: entering the viewer must replace the library toolbar,
    /// rather than leaving grid, filter, sort, and search controls visible.
    @MainActor
    func test_viewerReplacesLibraryToolbar() throws {
        prepareViewerWithVisibleLibrarySidebar()
        let mainWindow = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        let librarySearch = app.searchFields["libraryToolbarSearch"]
        let librarySearchButton = app.buttons["libraryToolbarSearchButton"]
        let libraryViewMode = app.descendants(matching: .any)["libraryToolbarViewMode"]
        let libraryFilter = app.buttons["line.3.horizontal.decrease.circle"]
        let librarySort = app.menuButtons["arrow.up.arrow.down"]
        let viewerBack = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(viewerBack.waitForExistence(timeout: 5),
                      "Viewer toolbar should preserve the native Back action")
        XCTAssertTrue(app.descendants(matching: .any)["sidebar-allPhotos"].waitForExistence(timeout: 3),
                      "Viewer should inherit the visible Library sidebar")
        XCTAssertFalse(app.descendants(matching: .any)["viewerToolbarContext"].exists,
                       "Viewer should not duplicate the window's date and position in a principal item")
        XCTAssertTrue(app.buttons["viewerToolbarShare"].waitForExistence(timeout: 3),
                      "Viewer toolbar should expose Share as a primary action")
        XCTAssertFalse(app.buttons["viewerToolbarFavorite"].exists)
        // Rotation is an edit command, so it lives inside the Viewer's More
        // menu instead of holding a permanent toolbar slot.
        let viewerMore = app.menuButtons["viewerToolbarMore"]
        XCTAssertTrue(viewerMore.waitForExistence(timeout: 3),
                      "Viewer toolbar should expose the More menu")
        viewerMore.click()
        XCTAssertTrue(app.menuItems[TestCopy.string("contextMenuRotateSubmenu")].waitForExistence(timeout: 2),
                      "The More menu should keep rotation choices one level in")
        app.typeKey(.escape, modifierFlags: [])
        let inspectorButton = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspectorButton.waitForExistence(timeout: 3),
                      "Viewer toolbar should expose the information inspector")
        XCTAssertEqual(
            viewerBack.frame.width,
            inspectorButton.frame.width,
            accuracy: 1,
            "Back and single-action toolbar buttons should share one width metric"
        )
        XCTAssertEqual(
            viewerBack.frame.height,
            inspectorButton.frame.height,
            accuracy: 1,
            "Back and single-action toolbar buttons should share one height metric"
        )
        XCTAssertTrue(app.menuButtons["viewerToolbarMore"].waitForExistence(timeout: 3),
                      "Secondary viewer actions should live in the More menu")
        XCTAssertFalse(librarySearch.exists,
                       "Viewer toolbar should remove library search")
        XCTAssertFalse(libraryViewMode.exists,
                       "Viewer toolbar should remove library view-mode controls")
        XCTAssertFalse(libraryFilter.exists,
                       "Viewer toolbar should remove library filtering controls")
        XCTAssertFalse(librarySort.exists,
                       "Viewer toolbar should remove library sorting controls")

        inspectorButton.click()
        let inspector = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3),
                      "The toolbar action should present the in-window photo inspector")
        let inspectorWindow = app.dialogs["ImageGallery.PhotoInspector"]
        XCTAssertFalse(inspectorWindow.exists,
                       "Details should be anchored inside the main Viewer window, not a utility panel")
        XCTAssertGreaterThanOrEqual(inspector.frame.width, 300)
        XCTAssertGreaterThanOrEqual(inspector.frame.height, 480)
        XCTAssertTrue(mainWindow.frame.contains(inspector.frame),
                      "The inspector frame should be contained by the main window")
        let nextPhoto = app.buttons["viewerNextPhoto"]
        XCTAssertTrue(nextPhoto.exists,
                      "The first viewer fixture should expose a next-photo action independently of the inspector")
        XCTAssertLessThanOrEqual(
            nextPhoto.frame.maxX,
            inspector.frame.minX,
            "The details drawer must reserve trailing canvas space instead of covering the next-photo control"
        )
        let noteEditor = app.textFields["photoInfoNoteEditor"]
        XCTAssertTrue(noteEditor.waitForExistence(timeout: 3),
                      "The Inspector should expose an editable, VoiceOver-addressable note field")
        XCTAssertTrue(app.descendants(matching: .any)["photoInfoRevealInFinder"].waitForExistence(timeout: 3),
                      "The Inspector should expose a direct Finder action")
        XCTAssertTrue(app.datePickers["photoCaptureDateEditor"].exists,
                      "Capture date should have one editable source of truth")
        let note = "NP9021 ifz searchable note"
        noteEditor.click()
        noteEditor.typeText(note)
        XCTAssertEqual(noteEditor.value as? String, note,
                       "Typing viewer shortcut letters into the note must not trigger viewer actions")
        XCTAssertTrue(noteEditor.exists,
                      "Typing Viewer shortcut letters into the note must keep the editor active")
        app.buttons["photoInfoInspectorClose"].click()
        XCTAssertTrue(inspector.waitForNonExistence(timeout: 3),
                      "Closing the in-window inspector should restore the unobstructed viewer canvas")

        inspectorButton.click()
        let reopenedNoteEditor = app.textFields["photoInfoNoteEditor"]
        XCTAssertTrue(reopenedNoteEditor.waitForExistence(timeout: 3))
        XCTAssertEqual(reopenedNoteEditor.value as? String, note,
                       "Closing and reopening the Inspector must preserve the committed note")

        // Exercise the same window host again. This catches toolbar items that
        // survive in NSToolbar state after the first mode transition.
        viewerBack.click()
        XCTAssertTrue(inspector.waitForNonExistence(timeout: 3),
                      "Leaving the viewer should also hide its in-window inspector")
        XCTAssertTrue(librarySearchButton.waitForExistence(timeout: 3),
                      "Returning from the viewer should restore the search button")
        XCTAssertTrue(app.descendants(matching: .any)["sidebar-allPhotos"].waitForExistence(timeout: 3),
                      "Returning from the viewer should restore the prior Library sidebar state")
        XCTAssertTrue(libraryViewMode.waitForExistence(timeout: 3),
                      "Returning from the viewer should restore view-mode controls")
        assertLibraryToolbarSemantics()
        librarySearchButton.click()
        XCTAssertTrue(librarySearch.waitForExistence(timeout: 3))
        librarySearch.click()
        librarySearch.typeText("NP9021")
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 3),
                      "A newly saved note should immediately participate in Library search")
    }

    @MainActor
    private func assertInspectorWindowControlsMatchMainWindow(
        mainWindow: XCUIElement,
        inspectorWindow: XCUIElement
    ) {
        let mainClose = mainWindow.buttons[XCUIIdentifierCloseWindow]
        let mainMinimize = mainWindow.buttons[XCUIIdentifierMinimizeWindow]
        let inspectorClose = inspectorWindow.buttons[XCUIIdentifierCloseWindow]
        let inspectorMinimize = inspectorWindow.buttons[XCUIIdentifierMinimizeWindow]

        XCTAssertTrue(mainClose.exists && mainMinimize.exists)
        XCTAssertTrue(inspectorClose.exists && inspectorMinimize.exists)
        XCTAssertEqual(inspectorClose.frame.width, mainClose.frame.width, accuracy: 1)
        XCTAssertEqual(inspectorClose.frame.height, mainClose.frame.height, accuracy: 1)
        XCTAssertEqual(
            inspectorMinimize.frame.midX - inspectorClose.frame.midX,
            mainMinimize.frame.midX - mainClose.frame.midX,
            accuracy: 1,
            "Inspector traffic-light spacing should match the primary window"
        )
    }

    /// Escape returns from the viewer to the same library window.
    ///   验证:
    ///     - 选中 cell + ⌘↩ → 沉浸式 view 出现
    ///     - top chrome "在 Finder 中显示" button 出现 (V6.95.1 chrome 模板)
    ///     - Esc 关闭 → 回到 grid, cell 仍可见
    ///   防 regression: GridViewModel.enterImmersiveFromSelection / onReturn handler 改
    @MainActor
    func test_dismissViewerWithEscape() throws {
        // 1 张测试图已通过启动 fixture 导入。
        // V6.95.1 范式: top chrome 显示 "在 Finder 中显示" button
        //   Copy.Feedback.immersiveRevealInFinder = "在 Finder 中显示" (Copy+EmptyState.swift)
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5),
                      "The fixture should open in the viewer")

        // Esc 关闭 (V6.95.1 follow-up-12 范式)
        app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])

        let returnedCell = firstPhotoCell()
        XCTAssertTrue(returnedCell.waitForExistence(timeout: 5),
                      "Escape should return to the photo grid")
        let returnedValue = String(describing: returnedCell.value)
        XCTAssertTrue(returnedValue.contains(TestCopy.string("accessibilitySelected")),
                      "Returning should preserve the displayed photo selection")
        XCTAssertTrue(returnedValue.contains(TestCopy.string("a11yPhotoKeyboardFocused")),
                      "Escape should restore keyboard focus to the displayed thumbnail")
        XCTAssertFalse(returnedValue.contains("当前查看照片"),
                       "Viewer history must not appear as a persistent photo state")
    }

    /// Returning must reveal the existing native collection rather than
    /// rebuilding it at a default offset and scrolling the selection afterward.
    @MainActor
    func test_viewerReturnPreservesThumbnailFrame() throws {
        let viewerBack = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(viewerBack.waitForExistence(timeout: 5))
        viewerBack.click()

        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        let frameBeforeRoundTrip = cell.frame

        cell.doubleClick()
        XCTAssertTrue(viewerBack.waitForExistence(timeout: 5))
        viewerBack.click()

        let returnedCell = firstPhotoCell()
        XCTAssertTrue(returnedCell.waitForExistence(timeout: 5))
        XCTAssertEqual(returnedCell.frame.minX, frameBeforeRoundTrip.minX, accuracy: 1)
        XCTAssertEqual(returnedCell.frame.minY, frameBeforeRoundTrip.minY, accuracy: 1)
        XCTAssertEqual(returnedCell.frame.width, frameBeforeRoundTrip.width, accuracy: 1)
        XCTAssertEqual(returnedCell.frame.height, frameBeforeRoundTrip.height, accuracy: 1)
    }

    /// NP-1210: a presentation change must keep the same browsing context as
    /// Viewer return. The selected photo remains the shared anchor when the
    /// user switches through the list presentation and returns to the grid.
    @MainActor
    func test_viewModeRoundTripPreservesViewerReturnAnchor() throws {
        let viewer = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["viewerNextPhoto"].waitForExistence(timeout: 3))
        app.buttons["viewerNextPhoto"].click()
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"))
        app.buttons["viewerToolbarBack"].click()

        let returnAnchor = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label == 'import-fixture-2.png'")
        ).firstMatch
        XCTAssertTrue(returnAnchor.waitForExistence(timeout: 3))
        XCTAssertTrue(returnAnchor.isHittable)

        let modeMenu = app.descendants(matching: .any)["libraryToolbarViewMode"]
        XCTAssertTrue(modeMenu.waitForExistence(timeout: 3))
        modeMenu.click()
        // The library has exactly two presentations: native grid and native
        // list. The list renderer is a macOS `Table`, so its rows carry the
        // photo's accessibility label shipped by the grid.
        let listMode = app.menuItems[TestCopy.string("layoutModeList")]
        XCTAssertTrue(listMode.waitForExistence(timeout: 2),
                      "The view-mode menu should offer the list presentation")
        listMode.click()

        // The list renderer is a macOS `Table`; AppKit publishes it as an
        // outline whose rows carry each photo's column cells as static text.
        let list = app.outlines[TestCopy.string("a11yPhotoList")]
        XCTAssertTrue(list.waitForExistence(timeout: 3),
                      "The list presentation should mount the native photo table")
        captureDesignWindow("list")
        let listRow = list.staticTexts
            .matching(NSPredicate(format: "value BEGINSWITH 'import-fixture-2'"))
            .firstMatch
        XCTAssertTrue(listRow.waitForExistence(timeout: 3),
                      "The list presentation should expose every photo as a table row")
        listRow.click()
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 3),
                      "Return should open the focused list row in the Viewer")
        app.buttons["viewerToolbarBack"].click()

        modeMenu.click()
        let grid = app.menuItems[TestCopy.string("layoutModeSquareFit")]
        XCTAssertTrue(grid.waitForExistence(timeout: 2))
        grid.click()

        XCTAssertTrue(returnAnchor.waitForExistence(timeout: 3))
        XCTAssertTrue(returnAnchor.isHittable,
                      "Switching presentation must retain the Viewer return anchor in the visible grid")
        XCTAssertTrue(String(describing: returnAnchor.value).contains(TestCopy.string("accessibilitySelected")))
    }

    @MainActor
    func test_sidebarToggleWorksInViewer() throws {
        prepareViewerWithVisibleLibrarySidebar()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertTrue(
            sidebar.waitForExistence(timeout: 3),
            "Viewer should inherit the Library's visible sidebar"
        )

        let sidebarToggle = app.buttons["mainSidebarToggleButton"]
        XCTAssertTrue(
            sidebarToggle.waitForExistence(timeout: 3),
            "Viewer should expose the custom sidebar toolbar toggle"
        )

        sidebarToggle.click()
        XCTAssertTrue(
            sidebar.waitForNonExistence(timeout: 3),
            "The toolbar button should hide the sidebar in Viewer"
        )

        sidebarToggle.click()
        XCTAssertTrue(
            sidebar.waitForExistence(timeout: 3),
            "The toolbar button should reveal the sidebar again"
        )
    }

    @MainActor
    func test_viewerInheritsHiddenLibrarySidebar() throws {
        let viewerBack = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(viewerBack.waitForExistence(timeout: 5))
        viewerBack.click()

        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertTrue(sidebar.waitForExistence(timeout: 3))

        let sidebarToggle = app.buttons["mainSidebarToggleButton"]
        XCTAssertTrue(sidebarToggle.waitForExistence(timeout: 3))
        sidebarToggle.click()
        XCTAssertTrue(sidebar.waitForNonExistence(timeout: 3))

        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 3))
        cell.doubleClick()

        XCTAssertTrue(viewerBack.waitForExistence(timeout: 3))
        XCTAssertFalse(
            sidebar.exists,
            "Viewer should inherit the Library's hidden sidebar"
        )
    }

    /// NP-1001 / NP-1005: pressure the real AppKit toolbar replacement route.
    /// Every return verifies the semantic identity that previously drifted
    /// between Zoom, Favorite, and Share.
    @MainActor
    func test_libraryViewerToolbarRoundTripsPreserveAccessibilitySemantics() throws {
        zoomMainWindowForToolbarProbe()
        for transition in 1...20 {
            XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 3),
                          "Viewer should be ready for round trip \(transition)")
            app.buttons["viewerToolbarBack"].click()

            XCTAssertTrue(app.descendants(matching: .any)["libraryToolbarViewMode"].waitForExistence(timeout: 3),
                          "Library toolbar should return on round trip \(transition)")
            assertLibraryToolbarSemantics()

            firstPhotoCell().doubleClick()
        }
    }

    /// The probe locks the toolbar identity that must survive every Viewer
    /// round trip: the four controls that are actual toolbar buttons. Share is
    /// deliberately *not* one of them — it lives in the selection "More" menu
    /// so the toolbar does not carry two outward arrows next to Export. The
    /// menu itself stays mounted in every selection state, which is what this
    /// asserts instead of a button that no longer exists.
    @MainActor
    private func assertLibraryToolbarSemantics() {
        XCTAssertTrue(app.sliders["libraryThumbnailZoomSlider"].exists)
        XCTAssertFalse(app.buttons["libraryToolbarFavorite"].exists)
        XCTAssertEqual(app.buttons["libraryToolbarImport"].label, TestCopy.string("a11yToolbarImport"))
        XCTAssertEqual(app.buttons["libraryToolbarExport"].label, TestCopy.string("a11yToolbarExport"))
        XCTAssertEqual(app.buttons["libraryToolbarDelete"].label, TestCopy.string("toolbarMoveToRecycleBin"))
        XCTAssertEqual(app.buttons["importMessagesButton"].label, TestCopy.string("messageCenterTitle"))
        XCTAssertTrue(
            app.descendants(matching: .any)["libraryToolbarSelectionActions"].exists,
            "The selection actions menu should stay mounted so Share remains reachable"
        )
    }

    /// The test-only auto-open route can create the Viewer before SwiftUI
    /// applies the Library scene's default size. Zoom the existing native
    /// window so this probe measures toolbar replacement, not AppKit overflow
    /// behavior (covered separately by SidebarGridResizeTest).
    @MainActor
    private func zoomMainWindowForToolbarProbe() {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 3))
        app.menuBars.menuBarItems[TestSystemCopy.windowMenu.text].click()
        let zoom = app.menuItems[TestCopy.string("zoomPopoverTitle")]
        XCTAssertTrue(zoom.waitForExistence(timeout: 2))
        zoom.click()
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in window.frame.width >= 1_200 },
            object: window
        )
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 3), .completed)
    }

    @MainActor
    private func prepareViewerWithVisibleLibrarySidebar() {
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        app.buttons["viewerToolbarBack"].click()
        zoomMainWindowForToolbarProbe()
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        if !sidebar.waitForExistence(timeout: 2) {
            app.buttons["mainSidebarToggleButton"].click()
        }
        XCTAssertTrue(sidebar.waitForExistence(timeout: 3))
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 3))
        photo.doubleClick()
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
    }

    /// NP-406: keyboard, button, and trackpad-style navigation must update the
    /// same viewer context, title, selection, and return anchor.
    @MainActor
    func test_immersiveNavigation_arrowsAndDismiss() throws {
        let viewer = app.windows.firstMatch
        XCTAssertTrue(viewer.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["viewerToolbarContext"].exists)
        let inspector = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        let inspectorX = inspector.frame.midX
        XCTAssertTrue(viewer.title.contains("1 / 3"),
                      "Viewer should start at the first fixture; actual title: \(viewer.title)")
        XCTAssertFalse(app.buttons["viewerPreviousPhoto"].exists,
                       "The first photo must not expose a misleading previous action")
        XCTAssertTrue(app.buttons["viewerNextPhoto"].waitForExistence(timeout: 3))

        app.typeKey(XCUIKeyboardKey.rightArrow, modifierFlags: [])
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"),
                      "Window title and toolbar count must stay synchronized")

        app.buttons["viewerNextPhoto"].click()
        XCTAssertTrue(waitForTitle(viewer, containing: "3 / 3"))
        XCTAssertEqual(inspector.frame.midX, inspectorX, accuracy: 1)
        XCTAssertFalse(app.buttons["viewerNextPhoto"].exists,
                       "The last photo must not expose a misleading next action")

        // A two-finger trackpad swipe reaches the app as horizontal scroll
        // travel, and the viewer observes exactly that event. XCTest can
        // synthesize it faithfully, whereas a mouse drag has to reproduce the
        // press-then-travel sequence SwiftUI's DragGesture expects.
        swipeViewer(viewer, deltaX: 60, expecting: "2 / 3")
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"),
                      "Swipe navigation must update the shared viewer state; title=\(viewer.title)")

        // Each real UI route performs a synchronized round trip. The pure
        // state test carries the 100-transition pressure volume because
        // repeated coordinate drags and disappearing edge buttons create
        // stale XCUITest elements rather than meaningful product pressure.
        app.typeKey(XCUIKeyboardKey.rightArrow, modifierFlags: [])
        XCTAssertTrue(waitForTitle(viewer, containing: "3 / 3"))
        XCTAssertEqual(inspector.frame.midX, inspectorX, accuracy: 1)
        app.typeKey(XCUIKeyboardKey.leftArrow, modifierFlags: [])
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"))

        app.buttons["viewerNextPhoto"].click()
        XCTAssertTrue(waitForTitle(viewer, containing: "3 / 3"))
        XCTAssertEqual(inspector.frame.midX, inspectorX, accuracy: 1)
        app.buttons["viewerPreviousPhoto"].click()
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"))

        swipeViewer(viewer, deltaX: -60, expecting: "3 / 3")
        XCTAssertTrue(waitForTitle(viewer, containing: "3 / 3"),
                      "A leftward swipe must advance to the next photo; title=\(viewer.title)")
        swipeViewer(viewer, deltaX: 60, expecting: "2 / 3")
        XCTAssertTrue(waitForTitle(viewer, containing: "2 / 3"),
                      "A rightward swipe must return to the previous photo; title=\(viewer.title)")

        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 5))
        let returnAnchor = app.groups.matching(
            NSPredicate(format: "identifier BEGINSWITH 'photoCell-' AND label == 'import-fixture-2.png'")
        ).firstMatch
        XCTAssertTrue(returnAnchor.waitForExistence(timeout: 3),
                      "Returning should keep the viewer's current photo in the grid")
        XCTAssertTrue(returnAnchor.isHittable,
                      "Returning should scroll the current photo into the visible grid viewport")
        XCTAssertTrue(String(describing: returnAnchor.value).contains(TestCopy.string("accessibilitySelected")),
                      "Returning should keep the displayed photo selected")
        XCTAssertTrue(String(describing: returnAnchor.value).contains(TestCopy.string("a11yPhotoKeyboardFocused")),
                      "Returning should restore keyboard focus to the displayed photo")
        XCTAssertFalse(String(describing: returnAnchor.value).contains("当前查看照片"),
                       "Viewer history must not appear as a persistent AX state")

        let firstCell = firstPhotoCell()
        firstCell.click()
        XCTAssertFalse(String(describing: firstCell.value).contains(TestCopy.string("a11yPhotoKeyboardFocused")),
                       "Pointer selection must not be mislabeled as keyboard focus")
        XCTAssertFalse(String(describing: returnAnchor.value).contains("当前查看照片"),
                       "Selecting another photo must not reveal stale Viewer history")

        app.typeKey(XCUIKeyboardKey.rightArrow, modifierFlags: [])
        XCTAssertTrue(String(describing: returnAnchor.value).contains(TestCopy.string("a11yPhotoKeyboardFocused")),
                      "Arrow navigation must expose a keyboard-focus AX state")
    }

    /// A two-finger horizontal swipe reaches the app as a scroll-wheel event
    /// delivered to the window under the pointer. Park the pointer over the
    /// viewer before XCTest synthesizes the wheel event, and calibrate the
    /// delta sign once from a viewer edge.
    @MainActor
    private func swipeViewer(_ viewer: XCUIElement, deltaX: Int32, expecting title: String) {
        let before = viewer.title
        let delta = deltaX * swipeDeltaSign
        if attemptSwipe(viewer, deltaX: delta, expecting: title) { return }
        // Only retry when nothing moved at all; otherwise an inverted retry
        // would navigate a second time instead of correcting the direction.
        guard viewer.title == before else { return }
        if attemptSwipe(viewer, deltaX: -delta, expecting: title) {
            swipeDeltaSign *= -1
        }
    }

    @MainActor
    private func attemptSwipe(_ viewer: XCUIElement, deltaX: Int32, expecting title: String) -> Bool {
        app.activate()
        viewer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).hover()
        viewer.scroll(byDeltaX: CGFloat(deltaX), deltaY: 0)
        return waitForTitle(viewer, containing: title, timeout: 2.5)
    }

    @MainActor
    private func waitForTitle(
        _ element: XCUIElement,
        containing text: String,
        timeout: TimeInterval = 3
    ) -> Bool {
        let predicate = NSPredicate(format: "title CONTAINS %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

}
