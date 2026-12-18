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
        let filename = app.descendants(matching: .any)["photoInfoInspectorFilename"]
        let toggle = app.buttons["mediaPlaybackToggle"]
        for (step, index) in [0, 1, 2, 3, 4, 3, 2, 1, 0].enumerated() {
            let expected = names[index]
            expectation(for: NSPredicate(format: "value == %@ OR label == %@", expected, expected), evaluatedWith: filename)
            waitForExpectations(timeout: 6)
            let playable = index == 1 || index == 2
            if playable {
                XCTAssertTrue(toggle.wait(for: \.isEnabled, toEqual: true, timeout: 8))
                XCTAssertEqual(toggle.label, "播放")
                if step < 4 {
                    toggle.click()
                    XCTAssertTrue(toggle.wait(for: \.label, toEqual: "暂停", timeout: 5))
                }
            } else {
                XCTAssertTrue(toggle.waitForNonExistence(timeout: 4))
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
