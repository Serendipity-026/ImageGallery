import XCTest

final class MultiAlbumUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_photoCanBeAddedToTwoAlbumsAndRemainVisibleInBoth() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let firstName = "NP903-A-\(UUID().uuidString.prefix(6))"
        let secondName = "NP903-B-\(UUID().uuidString.prefix(6))"
        try createAlbum(named: firstName)
        try createAlbum(named: secondName)

        let allPhotos = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertTrue(allPhotos.waitForExistence(timeout: 3))
        allPhotos.click()

        try setMembership(albumName: firstName)
        try setMembership(albumName: secondName)

        for albumName in [firstName, secondName] {
            let row = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", albumName))
                .firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 3))
            row.click()
            XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 3),
                          "The same photo should remain visible in \(albumName)")
        }
    }

    @MainActor
    func test_sidebarMoveMenuReflectsNewHierarchy() throws {
        let child = "Child-\(UUID().uuidString.prefix(6))"
        let parent = "Parent-\(UUID().uuidString.prefix(6))"
        try createAlbum(named: child)
        try createAlbum(named: parent)
        let sidebar = app.scrollViews.containing(.button, identifier: "sidebar-allAlbums").firstMatch
        let menu = app.windows["ImageGallery.MainWindow"].menuItems[TestCopy.string("albumMoveToParent")]
        func openMenu(_ name: String) {
            let row = sidebar.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            if !row.isHittable { sidebar.scroll(byDeltaX: 0, deltaY: -300) }
            row.rightClick()
            XCTAssertTrue(menu.waitForExistence(timeout: 3))
            menu.hover()
            XCTAssertTrue(menu.menuItems[TestCopy.string("albumFolderTopLevel")].waitForExistence(timeout: 3))
        }
        openMenu(child)
        XCTAssertFalse(menu.menuItems[child].exists)
        XCTAssertTrue(menu.menuItems[parent].waitForExistence(timeout: 3))
        menu.menuItems[parent].click()
        openMenu(parent)
        XCTAssertFalse(menu.menuItems[child].exists)
        XCTAssertFalse(menu.menuItems[parent].exists)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
    }

    @MainActor
    private func createAlbum(named name: String) throws {
        app.menuBars.menuBarItems[TestSystemCopy.fileMenu.text].click()
        let newAlbum = app.menuItems[TestCopy.string("menuNewAlbum") + "…"]
        XCTAssertTrue(newAlbum.waitForExistence(timeout: 3))
        newAlbum.click()
        let field = app.textFields[TestCopy.string("folderNamePlaceholder")]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText(name)
        field.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func setMembership(albumName: String) throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 3))
        cell.rightClick()
        // Context menus belong to the window-level accessibility tree after
        // AppKit presents them. Scope to the window to avoid the menu-bar
        // command with the same title.
        let addToAlbum = app.windows["ImageGallery.MainWindow"].menuItems[TestCopy.string("addToAlbum")]
        XCTAssertTrue(addToAlbum.waitForExistence(timeout: 3))
        addToAlbum.hover()
        let album = addToAlbum.menuItems[albumName]
        XCTAssertTrue(album.waitForExistence(timeout: 3))
        album.click()
    }
}
