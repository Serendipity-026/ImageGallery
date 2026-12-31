import XCTest

final class LocalVisionUITest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    override class var requiresUITestImportFixture: Bool { true }

    @MainActor
    func testExplicitAnalysisAndClear() {
        let cell = firstPhotoCell()
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        cell.doubleClick()
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        info.click()
        let analyze = app.buttons["visionStart"]
        XCTAssertTrue(analyze.waitForExistence(timeout: 5))
        let score = app.descendants(matching: .any)["visionScore"].firstMatch
        XCTAssertFalse(score.exists)
        analyze.click()
        XCTAssertTrue(score.waitForExistence(timeout: 12))
        app.buttons["visionClear"].click()
        XCTAssertTrue(analyze.waitForExistence(timeout: 5))
        XCTAssertFalse(score.exists)
    }
}
