import XCTest

class WorkflowBaselineCase: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportFixtureCount: Int { 60 }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? { (makeFallbackFixturePNG(scale: 0.25), "png") }
    @MainActor
    class var narrow: Bool { false }
    @MainActor
    class var density: String? { nil }
    @MainActor
    override class var additionalLaunchArguments: [String] {
        ["-uitest-appearance", "dark"] + (narrow ? ["-uitest-narrow-window", "1"] : [])
            + (density.map { ["-uitest-density-sample", $0] } ?? [])
    }

    @MainActor
    private func flatten(_ node: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        [node] + node.children.flatMap(flatten)
    }

    // Count each logical field once, including its value and any secondary line.
    // Offscreen rows still exist in the accessibility tree.
    @MainActor
    private func fields(in scroll: XCUIElementSnapshot) throws -> [String] {
        let nodes = flatten(scroll).filter { !$0.frame.isEmpty }
        let rows: [(String, [String])] = [
            (TestCopy.string("inspectorLabelRating"), ["photoInfoRating"]), (TestCopy.string("colorLabel"), ["photoInfoColorLabel"]),
            (TestCopy.string("inspectorLabelTags"), [TestCopy.string("emptyNoTags")]), (TestCopy.string("sidebarSectionAlbums"), ["photoInfoAlbums"]),
            (TestCopy.string("inspectorLabelNote"), ["photoInfoNoteEditor"]), (TestCopy.string("inspectorLabelFilename"), ["photoInfoRename"]),
            (TestCopy.string("tableColumnFileType"), []), (TestCopy.string("inspectorMaterialDate"), ["photoCaptureDateEditor", "photoInfoDateSource"]),
            (TestCopy.string("inspectorLabelDimensions"), []), (TestCopy.string("inspectorAspectRatio"), []), (TestCopy.string("inspectorLabelFileSize"), []),
            (TestCopy.string("inspectorLabelPath"), ["photoInfoPathToggle", "photoInfoPathCopy"]),
            (TestCopy.string("inspectorLabelFolder"), ["photoInfoRevealInFinder"])
        ]
        return try rows.compactMap { name, controls in
            let frames = try ([name] + controls).map { key in
                try XCTUnwrap(nodes.first {
                    let text = $0.value as? String ?? ""
                    return $0.identifier == key || $0.label == key || text == key || text.hasPrefix(key + ", ")
                }, key).frame
            }
            return scroll.frame.contains(frames.reduce(CGRect.null) { $0.union($1) }) ? name : nil
        }
    }

    @MainActor
    func measure() throws {
        let sample = type(of: self).density
        let mode = (type(of: self).narrow ? "narrow" : "wide") + (sample.map { "-" + $0 } ?? "")
        let batch = sample == nil ? "DS081" : "DS082"
        let window = app.windows["ImageGallery.MainWindow"]
        let grid = app.scrollViews["nativePhotoGrid"]
        let first = grid.groups.matching(NSPredicate(format: "label == 'import-fixture-1.png'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        let id = String(first.identifier.dropFirst("photoCell-".count))
        let origin = first.frame
        let snap = try window.snapshot()
        if sample != nil {
            let targets = (1...5).map { app.buttons["photoRating-\(id)-\($0)"].frame } + [app.buttons["photoColorLabel-\(id)"].frame]
            checkTargets(targets, name: mode + "-grid", allowedOverlap: 2)
        }
        let nodes = flatten(snap)
        let viewport = grid.frame.intersection(snap.frame)
        let cells = nodes.filter { $0.identifier.hasPrefix("photoCell-") && !$0.frame.isEmpty && !$0.label.isEmpty }
        let full = Set(cells.filter { viewport.contains($0.frame) }.map(\.identifier))
        let visible = Set(cells.filter { viewport.intersects($0.frame) }.map(\.identifier))
        print("\(batch)|\(mode)|\(snap.frame)|\(viewport)|\(origin)|full=\(full.count)|partial=\(visible.subtracting(full).count)")
        let sidebar = try XCTUnwrap(nodes.first {
            $0.elementType == .scrollView && $0.frame.maxX <= viewport.minX + 1 &&
                flatten($0).contains { $0.identifier == "sidebar-allPhotos" }
        })
        // Recent and large-file rows have no identifier. Section toggles have no numeric count.
        let rows = flatten(sidebar).filter {
            $0.elementType == .button && !$0.label.isEmpty && !$0.frame.isEmpty &&
                Int($0.value as? String ?? "") != nil
        }
        let complete = rows.filter { sidebar.frame.contains($0.frame) }
        let clipped = rows.filter { sidebar.frame.intersects($0.frame) && !sidebar.frame.contains($0.frame) }
        let columns = cells.filter { abs($0.frame.minY - origin.minY) < 1 && viewport.contains($0.frame) }.count
        print("\(batch)|\(mode)|columns=\(columns)|sidebar=\(complete.map(\.label))|partial=\(clipped.map(\.label))")
        XCTAssertGreaterThan(full.count, 0)
        XCTAssertGreaterThan(columns, 0)
        XCTAssertTrue(complete.contains { $0.identifier == "sidebar-allPhotos" })
        captureDesignWindow("workflow-\(mode)-grid")
        first.doubleClick()
        let toolbar = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(toolbar.waitForExistence(timeout: 5))
        XCTAssertTrue(window.title.contains("1 / 60"), window.title)
        toolbar.click()
        let star = app.buttons["photoInfoRating-3"]
        XCTAssertTrue(star.waitForExistence(timeout: 5))
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        let detail = try panel.scrollViews.firstMatch.snapshot()
        let attributes = try fields(in: detail)
        let colors = try XCTUnwrap(flatten(detail).first { $0.identifier == "photoInfoColorLabel" })
        print("\(batch)|\(mode)|details=\(detail.frame)|fields=\(attributes)|colors=\(colors.frame)")
        if sample == nil { XCTAssertTrue(attributes.contains(TestCopy.string("inspectorMaterialDate"))) }
        if let sample {
            try checkDensity(sample, mode: mode, rows: complete, cells: cells, detail: detail, id: id)
        }
        captureDesignWindow("workflow-\(mode)-details")
        if sample != nil {
            // Exercise the two sides of a shared boundary, 2 pt inside each target.
            let fourth = app.buttons["photoInfoRating-4"]
            fourth.coordinate(withNormalizedOffset: CGVector(dx: 2 / fourth.frame.width, dy: 0.5)).click()
            XCTAssertTrue(fourth.isSelected)
            star.coordinate(withNormalizedOffset: CGVector(dx: 1 - 2 / star.frame.width, dy: 0.5)).click()
            XCTAssertFalse(fourth.isSelected)
        } else {
            star.click()
        }
        XCTAssertTrue(star.isSelected)
        let blue = app.buttons["photoInfoColor-blue"]
        blue.click()
        XCTAssertTrue(blue.isSelected)
        if sample != nil {
            XCTAssertTrue(star.isSelected)
            XCTAssertFalse(app.buttons["photoInfoColor-green"].isSelected)
        }
        let note = app.textFields["photoInfoNoteEditor"]
        note.click()
        app.typeText("Review")
        toolbar.click()
        XCTAssertTrue(star.waitForNonExistence(timeout: 4))
        toolbar.click()
        XCTAssertTrue(note.waitForExistence(timeout: 4))
        XCTAssertEqual(note.value as? String, "Review")
        captureDesignWindow("workflow-\(mode)-edited")
        let scroll = panel.scrollViews.firstMatch
        if !attributes.contains(TestCopy.string("inspectorLabelFolder")) {
            scroll.scroll(byDeltaX: 0, deltaY: 420)
            XCTAssertTrue(scroll.frame.contains(app.buttons["photoInfoRevealInFinder"].frame))
            captureDesignWindow("workflow-\(mode)-location")
        }
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(star.waitForNonExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.isSelected)
        XCTAssertEqual(first.frame, origin)
        XCTAssertEqual(app.buttons["photoRating-\(id)-3"].value as? String, TestCopy.string("photoRatingSelected"))
        XCTAssertEqual(app.buttons["photoColorLabel-\(id)"].value as? String, TestCopy.string("colorLabelBlue"))
        captureDesignWindow("workflow-\(mode)-returned")

        // Compare the direct grid path with the viewer workflow on the same item.
        let rating = app.buttons["photoRating-\(id)-4"]
        if sample != nil {
            let third = app.buttons["photoRating-\(id)-3"]
            let center = third.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let halfPitch = (rating.frame.midX - third.frame.midX) / 2
            XCTAssertGreaterThan(halfPitch, 2)
            center.withOffset(CGVector(dx: halfPitch + 2, dy: 0)).click()
            XCTAssertEqual(rating.value as? String, TestCopy.string("photoRatingSelected"))
            center.withOffset(CGVector(dx: halfPitch - 2, dy: 0)).click()
            XCTAssertEqual(rating.value as? String, TestCopy.string("photoRatingUnselected"))
            XCTAssertEqual(third.value as? String, TestCopy.string("photoRatingSelected"))
            print("DS082|\(mode)|pitch=\(2 * halfPitch)|boundary=4,3")
        }
        rating.click()
        XCTAssertEqual(rating.value as? String, TestCopy.string("photoRatingSelected"))
        let color = app.buttons["photoColorLabel-\(id)"]
        color.click()
        let red = app.menuItems.matching(NSPredicate(
            format: "identifier == %@ AND (title == %@ OR title ENDSWITH %@)", "selectColorLabel:", TestCopy.string("colorLabelRed"), " " + TestCopy.string("colorLabelRed")
        )).firstMatch
        XCTAssertTrue(red.waitForExistence(timeout: 3))
        red.click()
        XCTAssertEqual(color.value as? String, TestCopy.string("colorLabelRed"))
        if sample != nil { return }
        app.typeKey("f", modifierFlags: .command)
        let search = app.searchFields["libraryToolbarSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        app.typeText("import-fixture-2.png")
        XCTAssertTrue(app.buttons["searchSuggestion-0"].waitForExistence(timeout: 5))
        captureDesignWindow("workflow-\(mode)-search")
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(toolbar.waitForExistence(timeout: 5))
        toolbar.click()
        let filename = app.buttons["photoInfoRename"]
        XCTAssertTrue(filename.waitForExistence(timeout: 4))
        XCTAssertTrue(filename.label == "import-fixture-2.png" || filename.value as? String == "import-fixture-2.png")
    }
}

final class WideWorkflowBaselineUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    func test_workflow() throws { try measure() }
}

final class NarrowWorkflowBaselineUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { true }
    @MainActor
    func test_workflow() throws { try measure() }
}

private extension WorkflowBaselineCase {
    @MainActor
    func checkTargets(_ frames: [CGRect], name: String, allowedOverlap: CGFloat = 0) {
        var overlaps = 0
        var maxWidth: CGFloat = 0
        for (index, frame) in frames.enumerated() {
            XCTAssertFalse(frame.isEmpty, name)
            for other in frames.dropFirst(index + 1) {
                let common = frame.intersection(other)
                if !common.isEmpty {
                    overlaps += 1
                    maxWidth = max(maxWidth, common.width)
                    XCTAssertFalse(other.contains(CGPoint(x: frame.midX, y: frame.midY)), name)
                }
            }
        }
        print("DS082|\(name)|targets=\(frames.count)|minWidth=\(frames.map(\.width).min() ?? 0)|minHeight=\(frames.map(\.height).min() ?? 0)|overlaps=\(overlaps)|maxOverlapWidth=\(maxWidth)")
        XCTAssertLessThanOrEqual(maxWidth, allowedOverlap, name)
    }

    @MainActor
    func checkDensity(_ sample: String, mode: String, rows: [XCUIElementSnapshot],
                      cells: [XCUIElementSnapshot], detail: XCUIElementSnapshot, id: String) throws {
        let browserGap: CGFloat = sample == "compact" ? 2 : sample == "relaxed" ? 8 : 4
        let detailGap: CGFloat = sample == "compact" ? 4 : sample == "relaxed" ? 12 : 8
        let sorted = rows.map(\.frame).sorted { $0.minY < $1.minY }
        XCTAssertGreaterThanOrEqual(sorted.count, 2)
        let rowGap = try XCTUnwrap(sorted.dropFirst().first).minY - XCTUnwrap(sorted.first).maxY
        XCTAssertEqual(rowGap, browserGap, accuracy: 0.5)
        checkTargets(sorted, name: mode + "-sidebar")
        let origin = try XCTUnwrap(cells.first { $0.identifier == "photoCell-" + id }).frame
        let nextX = try XCTUnwrap(cells.map(\.frame).filter { $0.minX > origin.midX }.map(\.minX).min())
        XCTAssertEqual(nextX - origin.maxX, browserGap, accuracy: 1)
        let nodes = flatten(detail)
        func rect(_ id: String) throws -> CGRect {
            try XCTUnwrap(nodes.first { $0.identifier == id }, id).frame
        }
        let gap = try rect("photoInfoColorLabel").minY - rect("photoInfoRating").maxY
        XCTAssertEqual(gap, detailGap, accuracy: 0.5)
        let stars = try (1...5).map { try rect("photoInfoRating-\($0)") }
        let colors = try ["none","red","orange","yellow","green","blue","pink","purple"].map { try rect("photoInfoColor-" + $0) }
        checkTargets(stars + colors, name: mode + "-inspector")
        XCTAssertTrue((stars + colors).allSatisfy { $0.width >= 24 && $0.height >= 24 && detail.frame.contains($0) })
        let dateRoom = try detail.frame.maxY - rect("photoInfoDateSource").maxY
        let filename = try rect("photoInfoRename")
        print("DS082|\(mode)|gridGap=\(nextX - origin.maxX)|rowGap=\(rowGap)|detailGap=\(gap)|dateRoom=\(dateRoom)|filename=\(filename.size)")
    }
}

final class NarrowCompactDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { true }
    @MainActor
    override class var density: String? { "compact" }
    @MainActor
    func test_density() throws { try measure() }
}

final class NarrowStandardDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { true }
    @MainActor
    override class var density: String? { "standard" }
    @MainActor
    func test_density() throws { try measure() }
}

final class NarrowRelaxedDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { true }
    @MainActor
    override class var density: String? { "relaxed" }
    @MainActor
    func test_density() throws { try measure() }
}

final class WideCompactDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { false }
    @MainActor
    override class var density: String? { "compact" }
    @MainActor
    func test_density() throws { try measure() }
}

final class WideStandardDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { false }
    @MainActor
    override class var density: String? { "standard" }
    @MainActor
    func test_density() throws { try measure() }
}

final class WideRelaxedDensityUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    override class var narrow: Bool { false }
    @MainActor
    override class var density: String? { "relaxed" }
    @MainActor
    func test_density() throws { try measure() }
}

final class DensityPreferenceUITest: WorkflowBaselineCase, @unchecked Sendable {
    @MainActor
    func test_samplesLeaveCustomThumbnailPreferencesIntact() throws {
        let arguments = app.launchArguments
        let zoom = app.sliders["libraryThumbnailZoomSlider"]
        let window = app.windows["ImageGallery.SettingsWindow"]
        let spacing = window.sliders["settingsThumbnailSpacingSlider"]
        let radius = window.sliders["settingsThumbnailCornerRadiusSlider"]
        func openSettings() {
            app.typeKey(",", modifierFlags: .command)
            if !spacing.waitForExistence(timeout: 1) {
                XCTAssertTrue(window.buttons[TestCopy.string("settingsCategoryViewing")].waitForExistence(timeout: 5))
                window.buttons[TestCopy.string("settingsCategoryViewing")].click()
            }
            XCTAssertTrue(spacing.waitForExistence(timeout: 4))
        }
        func value(_ slider: XCUIElement) throws -> Double {
            try XCTUnwrap(slider.value as? NSNumber).doubleValue
        }

        // Deliberately use a size between presets and a gap outside the three samples.
        XCTAssertTrue(zoom.waitForExistence(timeout: 8))
        zoom.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertEqual(try value(zoom), 176)
        openSettings()
        spacing.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        radius.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        XCTAssertEqual(try value(spacing), 9)
        XCTAssertEqual(try value(radius), 8)
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(window.waitForNonExistence(timeout: 4))

        for (sample, expectedGap) in [("compact", 2.0), ("relaxed", 8.0), ("standard", 9.0), ("normal", 9.0)] {
            app.terminate()
            app.launchArguments = arguments + (sample == "normal" ? [] : ["-uitest-density-sample", sample])
            app.launch()
            let grid = app.scrollViews["nativePhotoGrid"]
            let first = grid.groups.matching(NSPredicate(format: "label == 'import-fixture-1.png'")).firstMatch
            XCTAssertTrue(first.waitForExistence(timeout: 12))
            let origin = first.frame
            let cells = grid.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
            let next = try XCTUnwrap(cells.allElementsBoundByIndex.map(\.frame).filter {
                abs($0.minY - origin.minY) < 1 && $0.minX > origin.midX
            }.map(\.minX).min())
            let gap = next - origin.maxX
            XCTAssertEqual(gap, expectedGap, accuracy: 0.5)
            let size = try value(zoom)
            XCTAssertEqual(size, 176)
            openSettings()
            let storedGap = try value(spacing)
            let corner = try value(radius)
            XCTAssertEqual(storedGap, 9)
            XCTAssertEqual(corner, 8)
            print("DS083|\(sample)|size=\(size)|spacing=\(storedGap)|radius=\(corner)|gridGap=\(gap)")
            app.typeKey("w", modifierFlags: .command)
            XCTAssertTrue(window.waitForNonExistence(timeout: 4))
        }
    }
}
