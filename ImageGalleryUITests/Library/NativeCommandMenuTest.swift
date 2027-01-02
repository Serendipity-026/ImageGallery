//
//  NativeCommandMenuTest.swift
//  ImageGalleryUITests
//
//  NP-105: preserve standard macOS window, sidebar, and Services commands.
//

import XCTest

final class NativeCommandMenuTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_standardSidebarShortcutTogglesSidebar() {
        let allPhotos = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertTrue(allPhotos.waitForExistence(timeout: 3))

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(waitForNonexistence(allPhotos),
                      "Control-Command-S should hide the native sidebar")

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(allPhotos.waitForExistence(timeout: 3),
                      "Control-Command-S should restore the native sidebar")
    }

    @MainActor
    func test_commandNDoesNotDuplicateSingletonMainWindow() {
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 3),
                      "The initial main window must exist before testing Command-N")
        let initialWindowCount = app.windows.count
        XCTAssertEqual(initialWindowCount, 1)

        app.typeKey("n", modifierFlags: .command)
        let duplicateAppears = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in self.app.windows.count > initialWindowCount },
            object: app
        )
        duplicateAppears.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [duplicateAppears], timeout: 1), .completed)
        XCTAssertEqual(app.windows.count, initialWindowCount,
                       "Command-N must not create another shared-state main window")
    }

    @MainActor
    func test_windowLibraryCommandFocusesWithoutDuplicatingMainWindow() {
        let mainWindow = app.windows.firstMatch
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        XCTAssertEqual(app.windows.count, 1)

        app.menuBars.menuBarItems[TestSystemCopy.windowMenu.text].click()
        let libraryItems = app.menuItems.matching(identifier: TestCopy.string("showLibraryWindow"))
        XCTAssertEqual(libraryItems.count, 1,
                       "The app should expose one distinct Show Library command")
        let libraryItem = libraryItems.firstMatch
        XCTAssertTrue(libraryItem.waitForExistence(timeout: 3))
        libraryItem.click()

        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        XCTAssertEqual(app.windows.count, 1,
                       "Window > Library should focus the singleton instead of duplicating it")
    }

    @MainActor
    func test_commandMRemainsWindowMinimize() {
        let mainWindow = app.windows.firstMatch
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))
        XCTAssertTrue(mainWindow.isHittable)

        app.typeKey("m", modifierFlags: .command)

        let predicate = NSPredicate { _, _ in !mainWindow.isHittable }
        expectation(for: predicate, evaluatedWith: mainWindow)
        waitForExpectations(timeout: 3)
        XCTAssertNotEqual(app.state, .notRunning,
                          "Minimize should keep the application alive")
    }

    @MainActor
    func test_closingLastWindowKeepsAppAliveAndWindowMenuReopensIt() {
        let mainWindow = app.windows.firstMatch
        XCTAssertTrue(mainWindow.waitForExistence(timeout: 3))

        mainWindow.buttons[XCUIIdentifierCloseWindow].click()

        let noWindows = NSPredicate { _, _ in self.app.windows.count == 0 }
        expectation(for: noWindows, evaluatedWith: app)
        waitForExpectations(timeout: 3)
        XCTAssertNotEqual(app.state, .notRunning,
                          "Closing the last window should keep the application alive")

        app.activate()
        app.menuBars.menuBarItems[TestSystemCopy.windowMenu.text].click()
        let libraryItems = app.menuItems.matching(identifier: TestCopy.string("showLibraryWindow"))
        XCTAssertEqual(libraryItems.count, 1,
                       "A windowless singleton scene should keep one Show Library command")
        let showMainWindow = libraryItems.firstMatch
        XCTAssertTrue(showMainWindow.waitForExistence(timeout: 3),
                      "A windowless app should expose a Window-menu reopen action")
        showMainWindow.click()

        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 3),
                      "Window > Library should reopen the singleton main window")
    }

    @MainActor
    func test_servicesMenuIsPreserved() {
        app.menuBars.menuBarItems[TestCopy.string("appName")].click()
        XCTAssertTrue(
            app.menuItems[TestSystemCopy.servicesMenuItem.text].waitForExistence(timeout: 3),
            "The application menu should retain the system Services submenu"
        )
    }

    @MainActor
    private func waitForNonexistence(_ element: XCUIElement) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
    }
}
