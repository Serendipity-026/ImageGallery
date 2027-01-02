import XCTest

private enum ReadingSample {
    @MainActor
    static let pdf = URL(fileURLWithPath: "/System/Library/ProductDocuments/ProductGuides/ENERGY STAR.pdf")
}

final class RealMarkdownReadingUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        guard let url = Bundle(for: self).url(forResource: "feature-guide.md", withExtension: "txt") else { return nil }
        return (try? Data(contentsOf: url)).map { ($0, "md") }
    }
    @MainActor
    func test_featureGuide() throws {
        _ = try XCTUnwrap(Self.uiTestImportPayload)
        verifyReadingSample("md")
    }
}

final class RealPDFReadingUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        (try? Data(contentsOf: ReadingSample.pdf)).map { ($0, "pdf") }
    }
    @MainActor
    func test_systemGuide() throws {
        try XCTSkipUnless(Self.uiTestImportPayload != nil)
        verifyReadingSample("pdf")
    }
}

extension BaseUITestCase {
    @MainActor
    fileprivate func verifyReadingSample(_ name: String) {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        let window = app.windows["ImageGallery.MainWindow"]
        let start = ContinuousClock.now
        cell.doubleClick()
        let state = app.staticTexts["uiTestSharedTransitionState"]
        let painted = NSPredicate(format: "value CONTAINS 'painted=true' AND value CONTAINS 'visible=false'")
        let ready =
            XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: painted, object: state)], timeout: 6)
            == .completed
        print("ReadingSample \(name) marker=\(ready) elapsed=\(start.duration(to: .now)) window=\(window.frame.size)")
        print("ReadingLanding \(name) \(state.value as? String ?? "")")
        captureDesignWindow("read-\(name)-default")
        XCTAssertTrue(ready)
        app.typeKey("+", modifierFlags: .command)
        captureDesignWindow("read-\(name)-zoom")
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).scroll(byDeltaX: 0, deltaY: 420)
        captureDesignWindow("read-\(name)-scroll")
        app.buttons["viewerToolbarBack"].click()
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
    }
}

final class MarkdownTypographyUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }
    @MainActor
    override class var additionalLaunchArguments: [String] { ["-uitest-reduce-motion", "false"] }
    @MainActor
    override class var uiTestImportPayload: (Data, String)? {
        let text = """
            # 城市漫步笔记

            初冬的下午，沿着河岸向西走。一路上的照片和录音按日期归档，便于日后对照同一地点在不同季节的变化。

            ## 河岸与旧车站

            > 雾散之后，旧站台的轮廓才从树影中显现出来。远处偶尔传来一两声汽笛。

            ### 归档顺序

            99. 检查照片的拍摄时间，将跨日的文件放到对应日期的文件夹中。
            100. 将录音与现场笔记放在一起。

            #### 文件名示例

            ```swift
            let location = "旧车站"
            let name = "2026-12-12_" + location
            ```

            - [x] 核对日期
            - [ ] 补充照片说明
            """
        return (Data(text.utf8), "md")
    }

    @MainActor
    func test_chineseReadingRhythm() {
        verifyReadingSample("typography")
    }
}
