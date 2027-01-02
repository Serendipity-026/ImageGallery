//
//  SearchTest.swift
//  ImageGalleryUITests
//
//  Flow 6 — 搜索入口（工具栏）
//   - 验证: macOS 工具栏公开原生 SearchField
//
//  BaseUITestCase 子类
//

import XCTest

final class SearchTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_searchField_opensFromToolbar() throws {
        let button = app.buttons["libraryToolbarSearchButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 3))
        button.click()
        let searchField = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 3),
                      "Toolbar search should open a search panel")
        let window = app.windows["ImageGallery.MainWindow"]
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        XCTAssertFalse(app.buttons["searchClearWords"].exists)
        XCTAssertFalse((searchField.placeholderValue ?? "").isEmpty)
        captureDesignWindow("search-initial")
        XCTAssertEqual(searchField.frame.midX, (sidebar.frame.maxX + window.frame.maxX) / 2,
                       accuracy: 20, "Search should be centered in the content area")
    }

    @MainActor
    func test_clearWordsRetainsConditionsAndEditingFocus() {
        app.typeKey("f", modifierFlags: .command)
        let field = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        app.typeText("trip type:image")
        let clear = app.buttons["searchClearWords"]
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
        clear.click()
        XCTAssertEqual(field.value as? String, "type:image")
        let conditions = app.buttons["searchClearConditions"]
        XCTAssertTrue(conditions.waitForExistence(timeout: 3))
        conditions.click()
        XCTAssertEqual(field.value as? String, "")
        XCTAssertFalse(clear.exists)
        app.typeText("next")
        XCTAssertEqual(field.value as? String, "next")
    }

    @MainActor
    func test_ratingMenuSelectsAndResetsWithoutEditingQuery() {
        app.typeKey("f", modifierFlags: .command)
        let field = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        app.typeText("trip")
        let rating = app.descendants(matching: .any)["searchMenuRating"].firstMatch
        XCTAssertTrue(rating.waitForExistence(timeout: 3))
        rating.click()
        let unrated = app.menuItems[TestCopy.string("detailNoRating")].firstMatch
        XCTAssertTrue(unrated.waitForExistence(timeout: 3))
        unrated.click()
        let conditions = app.buttons["searchClearConditions"]
        XCTAssertTrue(conditions.waitForExistence(timeout: 3))
        rating.click()
        let reset = app.menuItems[TestCopy.string("searchAnyRating")].firstMatch
        XCTAssertTrue(reset.waitForExistence(timeout: 3))
        captureDesignWindow("search-rating")
        reset.click()
        XCTAssertTrue(conditions.waitForNonExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, "trip")
    }

    /// NP-003 / NP-104: Find hands first responder to the native search field;
    /// Escape clears the query first and leaves the field on the second press.
    @MainActor
    func test_commandF_focusesToolbarSearchField() throws {
        let searchField = app.searchFields["libraryToolbarSearch"]
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(searchField.waitForExistence(timeout: 3),
                      "Command-F should open and focus the search panel")
        app.typeText("104")
        XCTAssertEqual(searchField.value as? String, "104",
                       "Command-F should focus the toolbar search field")

        app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
        XCTAssertEqual(searchField.value as? String, "",
                       "The first Escape should clear the search query")

        app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
        XCTAssertTrue(searchField.waitForNonExistence(timeout: 3),
                      "The second Escape should close the search panel")
    }

    /// NP-103: native text editing commands must win over photo commands while
    /// the toolbar search field owns first responder.
    @MainActor
    func test_textEditingCommandsAreNotInterceptedByPhotoShortcuts() throws {
        let button = app.buttons["libraryToolbarSearchButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 3))
        button.click()
        let searchField = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 3))
        searchField.click()
        // Plain shortcut letters must remain text while the native field owns
        // first responder; they must not trigger Viewer or Library actions.
        searchField.typeText("fz")
        XCTAssertEqual(searchField.value as? String, "fz")

        // Digits avoid dependence on the user's active input method.
        searchField.typeText("123")

        app.typeKey("a", modifierFlags: .command)
        app.typeKey("c", modifierFlags: .command)
        app.typeText("9")
        XCTAssertEqual(searchField.value as? String, "9",
                       "Command-A should select search text, not select photos")

        app.typeKey("a", modifierFlags: .command)
        app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])
        XCTAssertEqual(searchField.value as? String, "",
                       "Delete should edit search text, not delete photos")

        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(searchField.value as? String, "fz123",
                       "Command-C should copy search text, not selected photos")

        searchField.typeText("4")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(searchField.value as? String, "fz123",
                       "Command-Z should use the search field's native undo manager")
    }
}

final class SearchSuggestionTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_searchSuggestionKeyboardOpensViewerAndShowsEmptyState() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10),
                      "The imported fixture must be available before searching for it")
        let searchButton = app.buttons["libraryToolbarSearchButton"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 10))
        searchButton.click()
        let field = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("import-fixture")
        XCTAssertTrue(field.exists, "Search panel should stay open while typing")
        XCTAssertEqual(field.value as? String, "import-fixture")
        XCTAssertTrue(app.buttons["searchSuggestion-0"].waitForExistence(timeout: 10))
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["viewerToolbarBack"].waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.click()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText("no-such-material-519")
        XCTAssertTrue(app.staticTexts["searchSuggestionsEmpty"].waitForExistence(timeout: 5))
        captureDesignWindow("search")
        let clearWords = app.buttons["searchClearWords"]
        XCTAssertTrue(clearWords.waitForExistence(timeout: 2))
        XCTAssertEqual(clearWords.frame.midY, field.frame.midY, accuracy: 5)
        clearWords.click()
        XCTAssertEqual(field.value as? String, "")
    }
}
