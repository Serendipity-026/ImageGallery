//
//  RecentPhotosMenuTest.swift
//  ImageGalleryUITests
//
//  NP-106: Open Recent opens in-app; Finder reveal is separately named.
//

import XCTest

final class RecentPhotosMenuTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_openRecentOpensViewerAndKeepsFinderCommandSeparate() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10),
                      "Fixture import should populate Open Recent")

        let mainWindow = app.windows.firstMatch
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        XCTAssertEqual(app.windows.count, 1,
                       "The library scene should expose one shared-state main window")

        app.menuBars.menuBarItems["文件"].click()
        let openRecent = app.menuItems["最近打开"]
        openRecent.click()

        XCTAssertTrue(app.menuItems["在 Finder 中显示"].waitForExistence(timeout: 3),
                      "Finder reveal should be an explicitly named secondary command")
        let recentPhoto = openRecent
            .children(matching: .menu)
            .firstMatch
            .children(matching: .menuItem)["1. import-fixture.png"]
        XCTAssertTrue(recentPhoto.waitForExistence(timeout: 3))
        recentPhoto.click()

        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5),
                      "Choosing a recent photo should open it in the singleton library window")
        XCTAssertEqual(app.windows.count, 1,
                       "Open Recent must not create another main window")
    }
}
