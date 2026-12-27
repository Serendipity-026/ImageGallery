import AppKit
import XCTest

final class MixedViewerSequenceTests: MixedVideoNavigationUITestBase {
    override class var uiTestIncludesMixedImage: Bool { true }
    override class var uiTestExtraImportPayload: (Data, String)? {
        guard let url = findTestImageURL(named: "sample-audio.m4a"),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, "m4a")
    }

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

    func testMixedActions() {
        let cell = app.groups.matching(NSPredicate(format: "label == %@", "story.md")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 12))
        cell.click()
        app.typeKey("a", modifierFlags: .command)
        captureDesignWindow("mixed-formats")
        app.typeKey("r", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.textFields["batchRenameTemplate"].waitForExistence(timeout: 5))
        app.typeText("review-{n}")
        XCTAssertTrue(app.staticTexts["预览"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["重命名 5 个文件"].exists)
        captureDesignWindow("formats-rename")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.textFields["batchRenameTemplate"].waitForNonExistence(timeout: 4))
        app.buttons["libraryToolbarSelectionInfo"].click()
        XCTAssertTrue(app.buttons["batchPhotoInfoRating-3"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["所选素材"].exists)
        XCTAssertFalse(app.staticTexts["尺寸"].exists)
        XCTAssertTrue(app.staticTexts["文件大小"].exists)
        captureDesignWindow("formats-batch")
    }

    func test_listMetadataColumnsStayAlignedAcrossMedia() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems["列表"].click()
        let table = app.outlines["素材列表"]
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

    func test_listShowInfoOpensPDFAndReturnsToTheSameRow() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 12))
        app.descendants(matching: .any)["libraryToolbarViewMode"].click()
        app.menuItems["列表"].click()
        let table = app.outlines["素材列表"]
        let pdf = table.staticTexts.matching(identifier: "listFileSize").element(boundBy: 3)
        XCTAssertTrue(pdf.waitForExistence(timeout: 6))
        pdf.rightClick()
        let info = app.menuItems["显示详情"]
        XCTAssertTrue(info.waitForExistence(timeout: 3))
        info.click()
        XCTAssertTrue(app.descendants(matching: .any)["photoInfoPDFPageCount"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.windows["ImageGallery.MainWindow"].title.contains("reading.pdf · 4 / 5"))
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(pdf.waitForExistence(timeout: 5))
        XCTAssertTrue(table.descendants(matching: .outlineRow).element(boundBy: 3).isSelected)
    }

    func test_showInfoOpensCurrentFileAndEscapeReturnsInTwoSteps() {
        let inspector = app.buttons["viewerToolbarInspector"]
        let filename = app.buttons["photoInfoRename"]
        let back = app.buttons["viewerToolbarBack"]
        for name in ["reading.pdf", "mixed-media.m4a", "story.md", "import-fixture.mp4", "first.png"] {
            let cell = app.groups.matching(NSPredicate(format: "label == %@", name)).firstMatch
            XCTAssertTrue(cell.waitForExistence(timeout: 10))
            cell.rightClick()
            let info = app.menuItems["显示详情"]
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
            XCTAssertTrue(app.menuItems["评分"].waitForExistence(timeout: 3))
            XCTAssertTrue(app.menuItems["在 Finder 中显示"].exists)
            XCTAssertEqual(app.menuItems["旋转"].exists, index == 0)
            XCTAssertEqual(app.menuItems["viewerImageZoomMenu"].exists, index == 0)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(more.exists)
            if index != 4 { app.typeKey(.rightArrow, modifierFlags: []) }
        }
        app.typeKey(.escape, modifierFlags: [])
        let current = app.groups.matching(NSPredicate(format: "label == %@", "story.md")).firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertTrue(current.isSelected)
    }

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
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "暂停", timeout: 5))
        app.buttons["viewerPreviousPhoto"].click()
        XCTAssertTrue(audio.waitForNonExistence(timeout: 5))
        XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertEqual(toggle.label, "播放")
        XCTAssertFalse(failure.exists)
    }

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
                XCTAssertEqual(toggle.label, "播放")
                XCTAssertTrue(duration.waitForExistence(timeout: 4))
                if step < 4 {
                    toggle.click()
                    XCTAssertTrue(toggle.wait(for: \.label, toEqual: "暂停", timeout: 5))
                }
            } else {
                XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
                XCTAssertFalse(duration.exists)
            }
            if step == 8 { break }
            if step < 5 {
                captureDesignWindow(["image-info", "video-info", "audio-info", "pdf-info", "markdown-info"][step])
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
