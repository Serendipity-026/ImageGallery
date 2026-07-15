import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct PhotoTableSelectionTests {
    @Test func singleTableRowBecomesActiveSelection() {
        let id = UUID()
        let result = PhotoTableSelection.state(from: [id], previous: .empty)

        #expect(result.selectedIDs == [id])
        #expect(result.lastSelectedID == id)
        #expect(result.selectedPhotoID == id)
    }

    @Test func multiTableSelectionKeepsExistingAnchorWhenPossible() {
        let anchor = UUID()
        let other = UUID()
        let previous = SelectionState(
            selectedIDs: [anchor],
            lastSelectedID: anchor,
            selectedPhotoID: anchor
        )

        let result = PhotoTableSelection.state(from: [anchor, other], previous: previous)

        #expect(result.selectedIDs == [anchor, other])
        #expect(result.lastSelectedID == anchor)
        #expect(result.selectedPhotoID == nil)
    }

    @Test func emptyTableSelectionClearsInspectorSelection() {
        let result = PhotoTableSelection.state(
            from: [],
            previous: SelectionState(selectedIDs: [UUID()], lastSelectedID: UUID(), selectedPhotoID: UUID())
        )

        #expect(result == .empty)
    }
}
