import CoreGraphics
import Testing
@testable import ImageGallery

struct GridLayoutReloadKeyTests {
    @Test func keepsSidebarAnimationWidthsWithinTheSameLayoutBucketStable() {
        let initial = GridLayoutReloadKey(columnCount: 4, cellSize: 224)
        let intermediate = GridLayoutReloadKey(columnCount: 4, cellSize: 255)

        #expect(initial == intermediate)
    }

    @Test func reloadsWhenColumnCountOrMeaningfulCellSizeChanges() {
        let initial = GridLayoutReloadKey(columnCount: 4, cellSize: 224)

        #expect(initial != GridLayoutReloadKey(columnCount: 5, cellSize: 224))
        #expect(initial != GridLayoutReloadKey(columnCount: 4, cellSize: 256))
    }
}
