import XCTest

final class DuplicateReviewUITest: BaseUITestCase {
    override class var requiresUITestImportFixture: Bool { true }
    override class var uiTestImportFixtureCount: Int { 3 }

    func test_triageAndDuplicateToolbarActionsAreAvailable() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))

        let unfiled = app.descendants(matching: .any)["sidebar-unfiled"]
        XCTAssertTrue(unfiled.waitForExistence(timeout: 3))
        unfiled.click()
        XCTAssertTrue(
            app.descendants(matching: .any)["triageWorkspaceStatus"].waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.buttons["triageWorkspaceContinue"].waitForExistence(timeout: 3))

        let duplicates = app.descendants(matching: .any)["sidebar-duplicates"]
        XCTAssertTrue(duplicates.waitForExistence(timeout: 3))
        duplicates.click()
        XCTAssertTrue(
            app.descendants(matching: .any)["duplicateReviewStatus"].waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.buttons["duplicateReviewCleanButton"].waitForExistence(timeout: 3))

        let attachment = XCTAttachment(screenshot: app.windows["ImageGallery.MainWindow"].screenshot())
        attachment.name = "workspace-toolbar-actions"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func test_reviewChooseKeeperAndMoveOtherCopiesToRecentlyDeleted() {
        XCTAssertTrue(firstPhotoCell().waitForExistence(timeout: 10))
        let duplicates = app.descendants(matching: .any)["sidebar-duplicates"]
        XCTAssertTrue(duplicates.waitForExistence(timeout: 3))
        duplicates.click()

        let review = app.descendants(matching: .any)["duplicateReviewList"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        let candidates = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'duplicateCandidate-'")
        )
        XCTAssertEqual(candidates.count, 3)
        candidates.element(boundBy: 1).click()

        let clean = app.buttons["duplicateReviewCleanButton"]
        XCTAssertTrue(clean.waitForExistence(timeout: 3))
        let attachment = XCTAttachment(screenshot: app.windows["ImageGallery.MainWindow"].screenshot())
        attachment.name = "np905-duplicate-review"
        attachment.lifetime = .keepAlways
        add(attachment)
        clean.click()

        let confirm = app.sheets.buttons["合并并移到最近删除"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.click()
        XCTAssertTrue(
            app.descendants(matching: .any)["duplicateReviewEmpty"].waitForExistence(timeout: 5)
        )
    }
}
