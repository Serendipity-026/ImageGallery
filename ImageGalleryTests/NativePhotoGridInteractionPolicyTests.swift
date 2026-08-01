import AppKit
import Testing
@testable import ImageGallery

struct NativePhotoGridInteractionPolicyTests {
    @MainActor
    @Test func narrowMarqueeOnlyReturnsItemsItIntersectsAcrossRows() throws {
        let layout = NativePhotoGridFlowLayout()
        let collectionView = NSCollectionView(
            frame: NSRect(x: 0, y: 0, width: 560, height: 500)
        )
        collectionView.collectionViewLayout = layout
        layout.updateGridMetrics(
            preferredCellWidth: 100,
            minimumCellWidth: 80,
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemCount(15)
        layout.prepare()

        let columns = try #require(layout.resolvedColumnCount)
        let firstFrame = try #require(
            layout.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))
        ).frame
        let secondRowFrame = try #require(
            layout.layoutAttributesForItem(at: IndexPath(item: columns, section: 0))
        ).frame
        let narrowColumnMarquee = NSRect(
            x: firstFrame.minX + 8,
            y: firstFrame.minY + 8,
            width: 12,
            height: secondRowFrame.maxY - firstFrame.minY - 16
        )

        let hits = Set(
            layout.layoutAttributesForElements(in: narrowColumnMarquee)
                .compactMap { $0.indexPath?.item }
        )

        #expect(hits == Set([0, columns]))
    }

    @Test func marqueeReplacesSelectionWithoutCommand() {
        let initial: Set<Int> = [1, 2]
        let hits: Set<Int> = [4, 5]

        #expect(
            NativePhotoGridMarqueeSelectionPolicy.selection(
                initial: initial,
                hits: hits,
                extendsSelection: false
            ) == hits
        )
    }

    @Test func commandMarqueeExtendsExistingSelection() {
        let result = NativePhotoGridMarqueeSelectionPolicy.selection(
            initial: Set([1, 2]),
            hits: Set([2, 3, 4]),
            extendsSelection: true
        )

        #expect(result == Set([1, 2, 3, 4]))
    }

    @Test func emptyMarqueeClearsUnlessCommandIsHeld() {
        let initial: Set<Int> = [1, 2]
        #expect(
            NativePhotoGridMarqueeSelectionPolicy.selection(
                initial: initial,
                hits: [],
                extendsSelection: false
            ).isEmpty
        )
        #expect(
            NativePhotoGridMarqueeSelectionPolicy.selection(
                initial: initial,
                hits: [],
                extendsSelection: true
            ) == initial
        )
    }

    @Test func keyboardFocusUsesDirectionalRangeEdge() {
        let selected: Set<IndexPath> = [
            IndexPath(item: 3, section: 0),
            IndexPath(item: 4, section: 0),
            IndexPath(item: 5, section: 0),
        ]

        #expect(
            NativePhotoGridKeyboardFocusPolicy.focusedIndexPath(
                after: 123,
                selectedIndexPaths: selected
            )?.item == 3
        )
        #expect(
            NativePhotoGridKeyboardFocusPolicy.focusedIndexPath(
                after: 125,
                selectedIndexPaths: selected
            )?.item == 5
        )
    }

    @Test func keyboardFocusIsNilForEmptySelection() {
        #expect(
            NativePhotoGridKeyboardFocusPolicy.focusedIndexPath(
                after: 124,
                selectedIndexPaths: []
            ) == nil
        )
    }
}
