import CoreGraphics
import Foundation
import Testing
@testable import ImageGallery

struct ThumbnailVisibleRegionTests {
    @Test func prefetchesRowsAroundViewportButExcludesVisibleItems() {
        let region = ThumbnailVisibleRegion(
            itemCount: 40,
            columns: 4,
            rowHeight: 100,
            contentTopInset: 0
        )

        // Viewport contains rows 2 and 3 (items 8...15). Two surrounding
        // rows on each side produce items 0...7 and 16...23.
        let indices = region.prefetchIndices(in: CGRect(x: 0, y: 200, width: 600, height: 200))
        #expect(indices == Array(0..<8) + Array(16..<24))
    }

    @Test func clampsAtFirstAndLastRows() {
        let region = ThumbnailVisibleRegion(
            itemCount: 10,
            columns: 4,
            rowHeight: 80,
            contentTopInset: 10
        )

        let indices = region.prefetchIndices(in: CGRect(x: 0, y: 10, width: 400, height: 80))
        #expect(indices == Array(4..<10))
    }
}
