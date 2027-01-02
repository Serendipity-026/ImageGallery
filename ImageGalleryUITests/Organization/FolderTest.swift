//
//  FolderTest.swift
//  ImageGalleryUITests
//
//  Flow 4 — 相簿入口（侧边栏）
//   - 验证: 相簿分区在空相簿数据下仍可访问
//
//  BaseUITestCase 子类
//

import XCTest

final class FolderTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_projectOverviewUsesSidebarSearchAndSharedToolbar() {
        let overview = app.descendants(matching: .any)["sidebar-allAlbums"]
        XCTAssertTrue(overview.waitForExistence(timeout: 5))
        let sidebar = app.scrollViews.containing(.button, identifier: "sidebar-allAlbums").firstMatch
        for delta in [CGFloat(300), -300] where !overview.isHittable {
            sidebar.scroll(byDeltaX: 0, deltaY: delta)
        }
        XCTAssertTrue(overview.isHittable, "Project overview should be reachable by scrolling the sidebar")
        overview.click()
        let messages = app.buttons["importMessagesButton"]
        XCTAssertTrue(messages.waitForExistence(timeout: 3))
        messages.click()
        let heading = app.staticTexts[TestCopy.string("messageCenterTitle")]
        XCTAssertTrue(heading.waitForExistence(timeout: 3))
        assertMessagesAnchored(to: messages)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(heading.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["albumOverviewEmpty"].waitForExistence(timeout: 5))
        captureDesignWindow("albums")
        let container = app.descendants(matching: .any)["albumOverview"]
        XCTAssertTrue(container.waitForExistence(timeout: 3))
        let emptyBounds = app.descendants(matching: .any).matching(identifier: "albumOverviewEmpty")
            .allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        XCTAssertEqual(emptyBounds.midY, container.frame.midY, accuracy: 50,
                       "The project empty state should be centered in the content area")
        XCTAssertTrue(app.buttons["albumOverviewCreate"].waitForExistence(timeout: 3))
        let sort = app.menuButtons["albumOverviewSort"]
        XCTAssertTrue(sort.exists)
        sort.click()
        app.menuItems[TestCopy.string("albumSortNewestCreated")].click()
        XCTAssertEqual(sort.value as? String, TestCopy.string("albumSortNewestCreated"))
        sort.click()
        app.menuItems[TestCopy.string("albumSortManual")].click()
        XCTAssertEqual(sort.value as? String, TestCopy.string("albumSortManual"))
        XCTAssertFalse(app.buttons["albumOverviewSearchButton"].exists)
        XCTAssertTrue(app.buttons["libraryToolbarSearchButton"].exists)
        app.buttons["albumOverviewCreate"].click()
        let name = app.textFields[TestCopy.string("folderNamePlaceholder")]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        let window = app.windows["ImageGallery.MainWindow"]
        let sidebarRow = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertEqual(name.frame.midX, (sidebarRow.frame.maxX + window.frame.maxX) / 2,
                       accuracy: 20, "Creation should be centered in the content area")
        name.typeText("Sample Project")
        name.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Sample Project")
        ).firstMatch.waitForExistence(timeout: 5))
        overview.click()
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "albumCard-")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        XCTAssertLessThan(card.frame.minY - container.frame.minY, 120,
                          "Existing projects should start near the top, not float in the center")
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(app.searchFields["libraryToolbarSearch"].waitForExistence(timeout: 4))
        app.typeText("absent-ds092")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts[TestCopy.string("emptyNoMatchSearch")].waitForExistence(timeout: 4))
        app.buttons[TestCopy.string("clearSearch")].firstMatch.click()
        XCTAssertTrue(card.waitForExistence(timeout: 4))
    }

    @MainActor
    func test_albumsSection_existsInSidebar() throws {
        let albumsSection = albumsDisclosure
        XCTAssertTrue(albumsSection.waitForExistence(timeout: 3),
                      "Sidebar should expose the albums section")
    }

    @MainActor
    func test_longAlbumNameRemainsDiscoverableInResizableSidebar() throws {
        let uniqueSuffix = String(UUID().uuidString.prefix(8))
        let longName = "2026 年夏季旅行与家人纪念照片精选收藏-\(uniqueSuffix)"
        let fileMenu = app.menuBars.menuBarItems[TestSystemCopy.fileMenu.text]
        XCTAssertTrue(fileMenu.waitForExistence(timeout: 3))
        fileMenu.click()

        let newAlbumItem = app.menuItems[TestCopy.string("menuNewAlbum") + "…"]
        XCTAssertTrue(newAlbumItem.waitForExistence(timeout: 3))
        newAlbumItem.click()

        let nameField = app.textFields[TestCopy.string("folderNamePlaceholder")]
        XCTAssertTrue(nameField.waitForExistence(timeout: 3))
        nameField.typeText(longName)
        captureDesignWindow("create-album")
        nameField.typeKey(.return, modifierFlags: [])

        let albumRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", uniqueSuffix))
            .firstMatch
        XCTAssertTrue(albumRow.waitForExistence(timeout: 3),
                      "Long album names should keep their complete AX label")
        XCTAssertGreaterThan(albumRow.frame.width, 0)
    }

    @MainActor
    private var albumsDisclosure: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", TestCopy.string("sidebarSectionAlbums")))
            .firstMatch
    }
}
