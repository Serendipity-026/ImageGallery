import AppKit
import Testing
@testable import ImageGallery

struct NativePhotoGridInteractionPolicyTests {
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
