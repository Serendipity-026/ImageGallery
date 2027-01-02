import XCTest

/// Guardrail for the compact filter inspector: filters apply live without a
/// chip row, the header exposes the shared inspector close affordance, and
/// Escape dismisses the panel in both inline and compact presentations.
final class FilterPanelUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func test_mediaKindsFitOneRowAndSupportMultipleChoices() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        let choices = ["image", "video", "audio", "document", "webLink"].map {
            panel.buttons["filterMediaKind-" + $0]
        }
        let first = choices[0].frame
        for choice in choices {
            XCTAssertTrue(choice.isHittable)
            XCTAssertEqual(choice.frame.midY, first.midY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(choice.frame.height, 24)
            XCTAssertTrue(panel.frame.contains(choice.frame))
        }
        captureDesignWindow("filter-default")
        choices[0].click()
        choices[1].click()
        XCTAssertTrue(panel.staticTexts["filterMultipleTypesHint"].waitForExistence(timeout: 3))
        captureDesignWindow("filter-multiple")
        panel.buttons["activeFiltersClearAll"].click()
        XCTAssertFalse(panel.staticTexts["filterMultipleTypesHint"].exists)
    }

    @MainActor
    func test_filterResizeControlAndFilterRemainAvailableAfterReopening() {
        let photo = firstPhotoCell()
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        let sidebar = app.descendants(matching: .any)["sidebar-allPhotos"]
        if sidebar.exists {
            app.buttons["mainSidebarToggleButton"].click()
            XCTAssertTrue(sidebar.waitForNonExistence(timeout: 5))
        }
        let filterButton = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.click()

        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        let handle = app.descendants(matching: .any)["filterInspectorResizeHandle"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(handle.waitForExistence(timeout: 5))
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertTrue(app.scrollViews["nativePhotoGrid"].frame.intersects(photo.frame))

        panel.buttons["filterMediaKind-image"].click()
        XCTAssertTrue(panel.buttons["activeFiltersClearAll"].waitForExistence(timeout: 3))
        panel.buttons["libraryFilterClose"].click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        filterButton.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(handle.waitForExistence(timeout: 3))
        XCTAssertTrue(panel.buttons["activeFiltersClearAll"].exists, "Reopening must preserve the filter")
    }

    @MainActor
    func test_filterPanelFiltersThenClosesWithEscapeAndCloseButton() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))

        let filterButton = app.buttons["libraryToolbarFilter"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5))
        filterButton.click()

        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        XCTAssertTrue(panel.staticTexts[TestCopy.string("a11yToolbarFilter")].waitForExistence(timeout: 2))

        XCTAssertFalse(
            panel.buttons[TestCopy.string("done")].exists,
            "The filter inspector uses the shared close control instead of Done"
        )

        let minimumOneStar = panel.buttons["filterRating-1"]
        XCTAssertTrue(minimumOneStar.waitForExistence(timeout: 3))
        minimumOneStar.click()

        let clearAll = panel.buttons["activeFiltersClearAll"]
        XCTAssertTrue(clearAll.waitForExistence(timeout: 3))
        clearAll.click()
        XCTAssertTrue(clearAll.waitForNonExistence(timeout: 3))

        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(
            panel.waitForNonExistence(timeout: 3),
            "Escape must dismiss the filter inspector without clicking the window"
        )

        filterButton.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))

        let closeButton = panel.buttons["libraryFilterClose"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 3))
        XCTAssertEqual(closeButton.label, TestCopy.string("filterCloseLabel"))
        XCTAssertEqual(closeButton.frame.size, CGSize(width: 24, height: 24))
        XCTAssertTrue(closeButton.isHittable)
        attachBaselineScreenshot(of: panel, named: "filter-panel-v2")
        closeButton.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
    }
}

final class LocalizedFilterPanelUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_typeChoicesStayReachableAcrossLanguagesAndAppearances() throws {
        for (language, appearance) in [
            ("en", "light"), ("zh-Hant", "dark"), ("zh-Hans", "light"),
            ("en", "dark"), ("zh-Hant", "light"), ("zh-Hans", "dark")
        ] {
            app.terminate()
            for (key, value) in [
                ("-AppleLanguages", "(\(language))"), ("-uitest-language", language),
                ("-uitest-appearance", appearance)
            ] {
                if let index = app.launchArguments.firstIndex(of: key) {
                    app.launchArguments[index + 1] = value
                } else {
                    app.launchArguments += [key, value]
                }
            }
            app.launch()
            let filter = app.buttons["libraryToolbarFilter"]
            XCTAssertTrue(filter.waitForExistence(timeout: 5))
            filter.click()
            let panel = app.descendants(matching: .any)["libraryFilterInspector"]
            XCTAssertTrue(panel.waitForExistence(timeout: 5))
            let choices = ["image", "video", "audio", "document", "webLink"].map {
                panel.buttons["filterMediaKind-" + $0]
            }
            let frames = choices.map(\.frame)
            for (index, choice) in choices.enumerated() {
                XCTAssertTrue(choice.isHittable)
                XCTAssertTrue(panel.frame.contains(frames[index]))
                XCTAssertFalse(frames[..<index].contains { $0.intersects(frames[index]) })
            }
            let rows = Dictionary(grouping: frames) { Int($0.midY.rounded()) }
            XCTAssertTrue([[5], [2, 3]].contains(rows.values.map(\.count).sorted()))
            captureDesignWindow("filter-" + language + "-" + appearance)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        }
    }
}
