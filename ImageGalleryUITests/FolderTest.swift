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

final class FolderTest: BaseUITestCase {
    func test_albumsSection_existsInSidebar() throws {
        let albumsSection = albumsDisclosure
        XCTAssertTrue(albumsSection.waitForExistence(timeout: 3),
                      "Sidebar should expose the albums section")
    }

    func test_longAlbumNameRemainsDiscoverableInResizableSidebar() throws {
        let uniqueSuffix = String(UUID().uuidString.prefix(8))
        let longName = "2026 年夏季旅行与家人纪念照片精选收藏-\(uniqueSuffix)"
        let fileMenu = app.menuBars.menuBarItems["文件"]
        XCTAssertTrue(fileMenu.waitForExistence(timeout: 3))
        fileMenu.click()

        let newAlbumItem = app.menuItems["新建相簿…"]
        XCTAssertTrue(newAlbumItem.waitForExistence(timeout: 3))
        newAlbumItem.click()

        let nameField = app.textFields["文件夹名称"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 3))
        nameField.typeText(longName)
        nameField.typeKey(.return, modifierFlags: [])

        let albumRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", uniqueSuffix))
            .firstMatch
        XCTAssertTrue(albumRow.waitForExistence(timeout: 3),
                      "Long album names should keep their complete AX label")
        XCTAssertGreaterThan(albumRow.frame.width, 0)
    }

    private var albumsDisclosure: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "相簿"))
            .firstMatch
    }
}
