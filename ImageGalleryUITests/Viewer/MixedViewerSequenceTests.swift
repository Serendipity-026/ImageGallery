import AppKit
import ImageIO
import XCTest

class MixedLibraryUITestBase: MixedVideoNavigationUITestBase, @unchecked Sendable {
    @MainActor
    override class var uiTestIncludesMixedImage: Bool { true }
    @MainActor
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

    @MainActor
    override class var additionalLaunchArguments: [String] {
        let data = NSMutableData()
        var bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
        guard let sink = CGDataConsumer(data: data),
              let pdf = CGContext(consumer: sink, mediaBox: &bounds, nil) else { return [] }
        pdf.beginPDFPage(nil)
        pdf.fill(CGRect(x: 20, y: 20, width: 40, height: 60))
        pdf.endPDFPage()
        pdf.closePDF()
        return ["-uitest-sequence-pdf", data.base64EncodedString()]
    }
}

final class MixedViewerSequenceTests: MixedLibraryUITestBase, @unchecked Sendable {
    @MainActor
    func test_batchFeedbackShowsOnlyChangedFiles() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let image = cells.matching(NSPredicate(format: "label == 'first.png'")).firstMatch
        let document = cells.matching(NSPredicate(format: "label == 'story.md'")).firstMatch
        XCTAssertTrue(document.waitForExistence(timeout: 12))
        image.click()
        app.typeKey("3", modifierFlags: .command)
        XCUIElement.perform(withKeyModifiers: [.command]) { document.click() }
        XCTAssertTrue(image.isSelected && document.isSelected)
        app.typeKey("3", modifierFlags: .command)
        app.buttons["importMessagesButton"].click()
        let panel = app.descendants(matching: .any)["messageCenterSurface"]
        let toggle = panel.disclosureTriangles["batchResultDetails"]
        XCTAssertTrue(panel.staticTexts["story.md"].waitForExistence(timeout: 3))
        XCTAssertFalse(toggle.exists)
        XCTAssertFalse(panel.staticTexts[TestCopy.string("messageCurrentStatus")].exists)
        XCTAssertFalse(panel.staticTexts["first.png"].exists)
        let shot = XCTAttachment(screenshot: panel.screenshot())
        shot.name = "design-safety-batch"
        shot.lifetime = .keepAlways
        add(shot)
        let undo = panel.buttons["toastUndoAction"]
        undo.click()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 3))
        XCTAssertTrue(panel.staticTexts["story.md"].waitForNonExistence(timeout: 3))
        XCTAssertFalse(panel.staticTexts[TestCopy.string("messageCurrentStatus")].exists)
        XCTAssertTrue(panel.disclosureTriangles["importResultDetails"].exists)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        app.typeKey("4", modifierFlags: .command)
        app.buttons["importMessagesButton"].click()
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        toggle.click()
        XCTAssertTrue(panel.staticTexts["story.md"].waitForExistence(timeout: 3))
        XCTAssertTrue(panel.staticTexts["first.png"].exists)
        let expanded = XCTAttachment(screenshot: panel.screenshot())
        expanded.name = "design-safety-multiple"
        expanded.lifetime = .keepAlways
        add(expanded)
    }

    @MainActor
    func test_libraryMenuTracksDocumentAndMixedSelection() {
        let cell = app.groups.matching(NSPredicate(format: "label == %@", "story.md")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        cell.click()
        let info = app.buttons["libraryToolbarSelectionInfo"]
        let more = app.menuButtons["libraryToolbarSelectionActions"]
        let items = app.windows["ImageGallery.MainWindow"].menuItems
        let originalFrame = more.frame
        for batch in [false, true] {
            if batch { app.typeKey("a", modifierFlags: .command) }
            XCTAssertEqual(info.isEnabled, batch)
            XCTAssertEqual(more.frame, originalFrame)
            more.click()
            XCTAssertTrue(items[TestCopy.string("inspectorLabelRating")].waitForExistence(timeout: 3))
            XCTAssertTrue(items[TestCopy.string("toolbarMoveToRecycleBin")].exists)
            XCTAssertFalse(items[TestCopy.string("contextMenuShowInfo")].exists)
            XCTAssertFalse(items[TestCopy.string("addToAlbum")].exists)
            XCTAssertTrue(items[TestCopy.string("menuNewAlbum") + "…"].isEnabled)
            XCTAssertFalse(items[TestCopy.string("addTag")].exists)
            XCTAssertEqual(items[TestCopy.string("contextMenuRotateSubmenu")].exists, batch)
            XCTAssertFalse(items[TestCopy.string("toolbarMarkupLabel")].exists)
            items[TestCopy.string("inspectorLabelRating")].hover()
            let clear = items[TestCopy.string("toolbarRatingClear")]
            XCTAssertTrue(clear.waitForExistence(timeout: 3))
            XCTAssertEqual(clear.isEnabled, batch)
            items[batch ? TestCopy.string("toolbarRatingClear") : TestCopy.format("ratingStars", 3)].click()
            XCTAssertTrue(clear.waitForNonExistence(timeout: 3))
        }
    }

    @MainActor
    func test_createProjectFromSelectionAndReturnFromViewer() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let image = cells.matching(NSPredicate(format: "label == 'first.png'")).firstMatch
        let document = cells.matching(NSPredicate(format: "label == 'story.md'")).firstMatch
        XCTAssertTrue(document.waitForExistence(timeout: 12))
        image.click()
        XCUIElement.perform(withKeyModifiers: [.command]) { document.click() }
        XCTAssertTrue(image.isSelected && document.isSelected)
        app.menuButtons["libraryToolbarSelectionActions"].click()
        let create = app.windows["ImageGallery.MainWindow"].menuItems[TestCopy.string("menuNewAlbum") + "…"]
        XCTAssertTrue(create.waitForExistence(timeout: 4))
        create.click()
        let field = app.textFields[TestCopy.string("folderNamePlaceholder")]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        app.typeText("   ")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(field.exists)
        let include = app.checkBoxes["includeSelectionInProject"]
        XCTAssertTrue(include.waitForExistence(timeout: 3))
        XCTAssertEqual(include.value as? Int, 0)
        app.typeText("Review")
        include.click()
        XCTAssertEqual(include.value as? Int, 1)
        captureDesignWindow("flow-project")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 4))
        XCTAssertTrue(image.isSelected && document.isSelected)
        app.typeKey(.return, modifierFlags: [])
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains("story.md"))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(back.waitForNonExistence(timeout: 4))
        XCTAssertTrue(document.waitForExistence(timeout: 4))
        XCTAssertTrue(image.isSelected && document.isSelected)
        captureDesignWindow("flow-return")
        let row = app.buttons.matching(NSPredicate(format: "label == 'Review'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.click()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: cells)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(image.exists && document.exists)
    }

    @MainActor
    func test_listSelectionSurvivesViewerReturn() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let sizes = table.staticTexts.matching(identifier: "listFileSize")
        XCTAssertTrue(sizes.firstMatch.waitForExistence(timeout: 5))
        sizes.firstMatch.click()
        app.typeKey("a", modifierFlags: .command)
        let info = app.buttons["libraryToolbarSelectionInfo"]
        XCTAssertTrue(info.isEnabled)
        app.typeKey(.return, modifierFlags: [])
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        back.click()
        XCTAssertTrue(table.waitForExistence(timeout: 5))
        XCTAssertTrue(info.isEnabled)
        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains(TestCopy.format("selectedCount", 5)))
        captureDesignWindow("flow-list-return")
    }

    @MainActor
    func testMixedActions() {
        let cell = app.groups.matching(NSPredicate(format: "label == %@", "story.md")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        cell.click()
        app.typeKey("a", modifierFlags: .command)
        captureDesignWindow("mixed-formats")
        app.typeKey("r", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.textFields["batchRenameTemplate"].waitForExistence(timeout: 5))
        app.typeText("review-{n}")
        XCTAssertTrue(app.staticTexts[TestCopy.string("batchRenamePreviewTitle")].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts[TestCopy.format("batchRenameSheetTitle", 5)].exists)
        captureDesignWindow("formats-rename")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.textFields["batchRenameTemplate"].waitForNonExistence(timeout: 4))
        app.buttons["libraryToolbarSelectionInfo"].click()
        XCTAssertTrue(app.buttons["batchPhotoInfoRating-3"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[TestCopy.string("batchInfoSelectionSection")].exists)
        XCTAssertFalse(app.staticTexts[TestCopy.string("inspectorLabelDimensions")].exists)
        XCTAssertTrue(app.staticTexts[TestCopy.string("inspectorLabelFileSize")].exists)
        captureDesignWindow("formats-batch")
    }

    @MainActor
    func test_listMetadataColumnsStayAlignedAcrossMedia() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let rows = table.descendants(matching: .outlineRow)
        XCTAssertTrue(rows.element(boundBy: 4).waitForExistence(timeout: 8))
        captureDesignWindow("numeric-list")
        let sizes = table.staticTexts.matching(identifier: "listFileSize").allElementsBoundByIndex.map(\.frame)
        let dates = table.staticTexts.matching(identifier: "listFileDate").allElementsBoundByIndex.map(\.frame)
        XCTAssertEqual(sizes.count, 5)
        XCTAssertEqual(dates.count, 5)
        let sizeEdge = try XCTUnwrap(sizes.first).maxX
        let dateEdge = try XCTUnwrap(dates.first).minX
        for (size, date) in zip(sizes, dates) {
            XCTAssertEqual(size.maxX, sizeEdge, accuracy: 1)
            XCTAssertEqual(date.minX, dateEdge, accuracy: 1)
            XCTAssertLessThan(size.maxX, date.minX)
            XCTAssertEqual(size.midY, date.midY, accuracy: 1)
        }
    }

    @MainActor
    func test_listShowInfoOpensPDFAndReturnsToTheSameRow() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems[TestCopy.string("layoutModeList")].click()
        let table = app.outlines[TestCopy.string("a11yPhotoList")]
        let pdf = table.staticTexts.matching(identifier: "listFileSize").element(boundBy: 3)
        XCTAssertTrue(pdf.waitForExistence(timeout: 6))
        pdf.rightClick()
        let info = app.menuItems[TestCopy.string("contextMenuShowInfo")]
        XCTAssertTrue(info.waitForExistence(timeout: 3))
        info.click()
        XCTAssertTrue(app.descendants(matching: .any)["photoInfoPDFPageCount"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains("reading.pdf · 4 / 5"))
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(pdf.waitForExistence(timeout: 5))
        XCTAssertTrue(table.descendants(matching: .outlineRow).element(boundBy: 3).isSelected)
    }

    @MainActor
    func test_showInfoOpensCurrentFileAndEscapeReturnsInTwoSteps() {
        let inspector = app.buttons["viewerToolbarInspector"]
        let filename = app.buttons["photoInfoRename"]
        let back = app.buttons["viewerToolbarBack"]
        for name in ["reading.pdf", "mixed-media.m4a", "story.md", "import-fixture.mp4", "first.png"] {
            let cell = app.groups.matching(NSPredicate(format: "label == %@", name)).firstMatch
            XCTAssertTrue(cell.waitForExistence(timeout: 10))
            cell.rightClick()
            let info = app.menuItems[TestCopy.string("contextMenuShowInfo")]
            XCTAssertTrue(info.waitForExistence(timeout: 3))
            info.click()
            XCTAssertTrue(filename.waitForExistence(timeout: 5), name)
            XCTAssertTrue(inspector.isSelected)
            XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains(name))
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(filename.waitForNonExistence(timeout: 4))
            XCTAssertTrue(back.exists)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(back.waitForNonExistence(timeout: 5))
            XCTAssertTrue(cell.isSelected)
        }
    }

    @MainActor
    func test_moreMenuKeepsFileActionsAndLimitsImageCommands() {
        let image = app.groups.matching(NSPredicate(format: "label == %@", "first.png")).firstMatch
        XCTAssertTrue(image.waitForExistence(timeout: 12))
        image.doubleClick()
        let more = app.menuButtons["viewerToolbarMore"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        let window = app.windows["ImageGallery.MainWindow"]
        for (index, name) in ["first.png", "import-fixture.mp4", "mixed-media.m4a", "reading.pdf", "story.md"].enumerated() {
            expectation(for: NSPredicate(format: "title CONTAINS %@", name), evaluatedWith: window)
            waitForExpectations(timeout: 5)
            more.click()
            XCTAssertTrue(window.menuItems[TestCopy.string("inspectorLabelRating")].waitForExistence(timeout: 3))
            XCTAssertTrue(window.menuItems[TestCopy.string("revealInFinder")].exists)
            XCTAssertEqual(window.menuItems[TestCopy.string("contextMenuRotateSubmenu")].exists, index == 0)
            XCTAssertEqual(window.menuItems["viewerImageZoomMenu"].exists, index == 0)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(more.exists)
            if index != 4 { app.typeKey(.rightArrow, modifierFlags: []) }
        }
        app.typeKey(.escape, modifierFlags: [])
        let current = app.groups.matching(NSPredicate(format: "label == %@", "story.md")).firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertTrue(current.isSelected)
    }

    @MainActor
    func test_failedVideoDoesNotDisableNextAudioOrReopenedVideo() {
        let video = app.groups.matching(NSPredicate(format: "label == %@", "import-fixture.mp4")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 15))
        video.doubleClick()
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("ImageGallery.UITest.InjectPlaybackFailure"), object: mediaFixtureToken,
            userInfo: nil, deliverImmediately: true
        )
        let failure = app.descendants(matching: .any)["mediaPlaybackError"]
        XCTAssertTrue(failure.waitForExistence(timeout: 5))
        captureDesignWindow("failure")
        app.buttons["viewerNextPhoto"].click()
        let audio = app.staticTexts["mixed-media.m4a"]
        XCTAssertTrue(audio.waitForExistence(timeout: 5))
        XCTAssertTrue(failure.waitForNonExistence(timeout: 5))
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        toggle.click()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: TestCopy.string("mediaPlaybackPause"), timeout: 5))
        app.buttons["viewerPreviousPhoto"].click()
        XCTAssertTrue(audio.waitForNonExistence(timeout: 5))
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(failure.exists)
    }

    @MainActor
    func test_forwardPlayingAndBackwardPausedKeepInspectorInSync() {
        let names = ["first.png", "import-fixture.mp4", "mixed-media.m4a", "reading.pdf", "story.md"]
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        // AppKit may enumerate recycled cells in creation order. Compare
        // visual rows and columns after accessibility labels have settled.
        func visibleNames() -> [String] {
            let records: [(CGRect, String)] = names.map { name in
                let cell = cells.matching(NSPredicate(format: "label == %@", name)).firstMatch
                return (cell.frame, cell.label)
            }
            let ordered = records.sorted {
                $0.0.minY == $1.0.minY ? $0.0.minX < $1.0.minX : $0.0.minY < $1.0.minY
            }
            return ordered.map { $0.1 }
        }
        let image = cells.matching(NSPredicate(format: "label == %@", names[0])).firstMatch
        XCTAssertTrue(image.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(cells.matching(NSPredicate(format: "label == %@", names[4])).firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(visibleNames(), names)
        image.doubleClick()
        app.typeKey("i", modifierFlags: [])
        let filename = app.buttons["photoInfoRename"]
        let toggle = app.buttons["mediaPlaybackToggle"]
        let window = app.windows["ImageGallery.MainWindow"]
        let size = app.descendants(matching: .any)["photoInfoFileSize"]
        let duration = app.descendants(matching: .any)["photoInfoDuration"]
        let pages = app.descendants(matching: .any)["photoInfoPDFPageCount"]
        let inspector = app.buttons["viewerToolbarInspector"]
        var initialSizeY: CGFloat?
        var initialInfoFrame: CGRect?
        for (step, index) in [0, 1, 2, 3, 4, 3, 2, 1, 0].enumerated() {
            let expected = names[index]
            expectation(for: NSPredicate(format: "value == %@ OR label == %@", expected, expected), evaluatedWith: filename)
            waitForExpectations(timeout: 6)
            XCTAssertTrue(window.title.contains("\(expected) · \(index + 1) / 5"), window.title)
            XCTAssertTrue(inspector.isSelected)
            XCTAssertTrue(size.waitForExistence(timeout: 3))
            if let initialSizeY, let initialInfoFrame {
                XCTAssertEqual(size.frame.midY, initialSizeY, accuracy: 1, expected)
                XCTAssertEqual(inspector.frame, initialInfoFrame, expected)
            } else {
                initialSizeY = size.frame.midY
                initialInfoFrame = inspector.frame
            }
            XCTAssertEqual(app.buttons["viewerToolbarZoomIn"].exists, index == 0, expected)
            if index == 3 {
                XCTAssertTrue(pages.waitForExistence(timeout: 4))
            } else {
                XCTAssertFalse(pages.exists)
            }
            let playable = index == 1 || index == 2
            if playable {
                XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 8))
                XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
                XCTAssertTrue(duration.waitForExistence(timeout: 4))
                if step < 4 {
                    toggle.click()
                    XCTAssertTrue(toggle.wait(for: \.label, toEqual: TestCopy.string("mediaPlaybackPause"), timeout: 5))
                }
            } else {
                XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
                XCTAssertFalse(duration.exists)
            }
            if step == 8 { break }
            if step < 5 {
                captureDesignWindow(["image-info", "video-info", "audio-info", "pdf-info", "markdown-info"][step])
            }
            let path = app.staticTexts["photoInfoPath"]
            XCTAssertFalse(path.exists, expected)
            if step == 0 {
                app.buttons["photoInfoPathToggle"].click()
                XCTAssertTrue(path.waitForExistence(timeout: 3))
            }
            let released = playable ? XCTNSNotificationExpectation(
                name: Notification.Name("ImageGallery.UITest.PlayerReleased"), object: mediaFixtureToken,
                notificationCenter: DistributedNotificationCenter.default()
            ) : nil
            app.typeKey(step < 4 ? .rightArrow : .leftArrow, modifierFlags: [])
            if let released { XCTAssertEqual(XCTWaiter.wait(for: [released], timeout: 6), .completed) }
        }
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        XCTAssertEqual(visibleNames(), names)
    }
}

final class MixedLibraryNavigationUITest: MixedLibraryUITestBase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] {
        super.additionalLaunchArguments + ["-uitest-delay-media-load", "1"]
    }

    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "motion-4k-hevc.mp4"),
              let data = try? Data(contentsOf: url) else {
            XCTFail("Missing 4K HEVC fixture")
            return nil
        }
        return (data, "mp4")
    }

    @MainActor
    override class func makeFallbackFixturePNG(scale: CGFloat) -> Data {
        // Keep the photographic sample within the launch argument budget.
        guard let url = findTestImageURL(named: "apollo.jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 160
              ] as CFDictionary),
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else {
            XCTFail("Missing photographic fixture")
            return Data()
        }
        return data
    }

    @MainActor
    func test_navigationWhileMediaLoadsKeepsTheFinalSelection() {
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let first = cells.matching(NSPredicate(format: "label == 'first.png'")).firstMatch
        let last = cells.matching(NSPredicate(format: "label == 'story.md'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        XCTAssertTrue(last.waitForExistence(timeout: 5))
        XCTAssertEqual(cells.count, 5)
        first.doubleClick()
        let window = app.windows["ImageGallery.MainWindow"]
        func waitForTitle(_ fragment: String) {
            expectation(for: NSPredicate(format: "title CONTAINS %@", fragment), evaluatedWith: window)
            waitForExpectations(timeout: 6)
        }
        waitForTitle("first.png · 1 / 5")
        for _ in 0..<4 { app.typeKey(.rightArrow, modifierFlags: []) }
        waitForTitle("story.md · 5 / 5")
        let toggle = app.buttons["mediaPlaybackToggle"]
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
        for _ in 0..<3 { app.typeKey(.leftArrow, modifierFlags: []) }
        waitForTitle("import-fixture.mp4 · 2 / 5")
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        toggle.click()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: TestCopy.string("mediaPlaybackPause"), timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        waitForTitle("mixed-media.m4a · 3 / 5")
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertEqual(toggle.label, TestCopy.string("mediaPlaybackPlay"))
        XCTAssertFalse(app.descendants(matching: .any)["mediaPlaybackError"].exists)
        app.buttons["viewerToolbarBack"].click()
        let audio = cells.matching(NSPredicate(format: "label == 'mixed-media.m4a'")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 5))
        XCTAssertTrue(audio.isSelected)
    }
}
