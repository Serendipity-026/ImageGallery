import CoreGraphics
import Foundation
import Testing
@testable import ImageGallery

struct GridMarqueeSelectionTests {
    @Test func selectsOnlyCellsIntersectingTheMarquee() {
        let ids = (0 ..< 6).map { _ in UUID() }

        let result = GridMarqueeSelection.selectedIDs(
            itemIDs: ids,
            rectangle: CGRect(x: 105, y: 5, width: 205, height: 95),
            columnCount: 3,
            cellSize: 100,
            spacing: 10,
            showsFilename: false
        )

        #expect(result == Set([ids[1], ids[2]]))
    }

    @Test func accountsForFilenameHeightWhenSelectingLaterRows() {
        let ids = (0 ..< 4).map { _ in UUID() }

        let result = GridMarqueeSelection.selectedIDs(
            itemIDs: ids,
            rectangle: CGRect(x: 0, y: 125, width: 100, height: 15),
            columnCount: 2,
            cellSize: 100,
            spacing: 10,
            showsFilename: true
        )

        #expect(result == Set([ids[2]]))
    }
}
