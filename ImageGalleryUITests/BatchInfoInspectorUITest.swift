import XCTest

final class BatchInfoInspectorUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_multipleSelectionOpensANativeBatchInspector() throws {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        app.typeKey("a", modifierFlags: .command)

        let infoButton = app.buttons["libraryToolbarInfo"]
        XCTAssertTrue(infoButton.waitForExistence(timeout: 3))
        infoButton.click()

        let inspector = app.descendants(matching: .any)["batchPhotoInfoInspector"]
        XCTAssertTrue(inspector.waitForExistence(timeout: 3))
        XCTAssertTrue(inspector.staticTexts["批量信息"].exists)
        XCTAssertTrue(inspector.staticTexts["已选 3 张"].exists)

        let attachment = XCTAttachment(screenshot: inspector.screenshot())
        attachment.name = "batch-info-inspector-multi-selection"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
