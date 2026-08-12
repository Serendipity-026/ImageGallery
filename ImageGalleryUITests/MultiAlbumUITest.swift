import XCTest

final class MultiAlbumUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }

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

    private func createAlbum(named name: String) throws {
        app.menuBars.menuBarItems["文件"].click()
        let newAlbum = app.menuItems["新建相簿…"]
        XCTAssertTrue(newAlbum.waitForExistence(timeout: 3))
        newAlbum.click()
        let field = app.textFields["文件夹名称"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText(name)
        field.typeKey(.return, modifierFlags: [])
    }

    private func setMembership(albumName: String) throws {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 3))
        cell.rightClick()
        // Context menus belong to the window-level accessibility tree after
        // AppKit presents them. Scope to the window to avoid the menu-bar
        // command with the same title.
        let addToAlbum = app.windows["ImageGallery.MainWindow"].menuItems["加入相簿"]
        XCTAssertTrue(addToAlbum.waitForExistence(timeout: 3))
        addToAlbum.hover()
        let album = addToAlbum.menuItems[albumName]
        XCTAssertTrue(album.waitForExistence(timeout: 3))
        album.click()
    }
}
