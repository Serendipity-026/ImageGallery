import XCTest
@testable import ImageGallery

final class ContextWorkspaceHeaderTests: XCTestCase {
    func testContextWorkflowHeadersShareAStableCompactHeight() {
        XCTAssertEqual(ContextWorkspaceHeader.Layout.height, 52)
        XCTAssertEqual(ContextWorkspaceHeader.Layout.progressMinimumWidth, 120)
        XCTAssertEqual(ContextWorkspaceHeader.Layout.progressMaximumWidth, 220)
    }
}
