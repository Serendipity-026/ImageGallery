import Foundation
import Testing
@testable import ImageGallery

/// Every Space entry point (AppKit grid, SwiftUI list, window-level surface)
/// funnels through this resolver. These tests pin the shared ordering rule so
/// focus location can never change which photos get previewed or where the
/// panel starts.
struct QuickLookSelectionResolverTests {
    private func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/tmp/\(name).jpg")
    }

    private func urlsByID(_ names: [String]) -> [String: URL] {
        Dictionary(uniqueKeysWithValues: names.map { ($0, url($0)) })
    }

    @Test func previewsFollowDisplayOrderNotSelectionOrder() {
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b", "c", "d"],
            fileURLsByID: urlsByID(["a", "b", "c", "d"]),
            selectedIDs: ["d", "b"],
            anchorID: nil
        )
        #expect(preview.fileURLs == [url("b"), url("d")])
        #expect(preview.startIndex == 0)
    }

    @Test func startsOnTheAnchoredPhotoWhenItIsSelected() {
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b", "c", "d"],
            fileURLsByID: urlsByID(["a", "b", "c", "d"]),
            selectedIDs: ["a", "b", "d"],
            anchorID: "d"
        )
        #expect(preview.fileURLs == [url("a"), url("b"), url("d")])
        #expect(preview.startIndex == 2)
    }

    @Test func fallsBackToFirstWhenAnchorIsNotSelected() {
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b", "c"],
            fileURLsByID: urlsByID(["a", "b", "c"]),
            selectedIDs: ["b", "c"],
            anchorID: "a"
        )
        #expect(preview.fileURLs == [url("b"), url("c")])
        #expect(preview.startIndex == 0)
    }

    @Test func skipsMissingFilesWithoutShiftingTheAnchorIndex() {
        // "b" cannot be located on disk. It is dropped from the preview list,
        // so anchored "d" must start at index 1 — not the unfiltered index 2.
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b", "c", "d"],
            fileURLsByID: urlsByID(["a", "c", "d"]),
            selectedIDs: ["a", "b", "d"],
            anchorID: "d"
        )
        #expect(preview.fileURLs == [url("a"), url("d")])
        #expect(preview.startIndex == 1)
    }

    @Test func anchorOnAMissingFileFallsBackToFirstPreviewable() {
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b", "c"],
            fileURLsByID: urlsByID(["a", "c"]),
            selectedIDs: ["a", "b", "c"],
            anchorID: "b"
        )
        #expect(preview.fileURLs == [url("a"), url("c")])
        #expect(preview.startIndex == 0)
    }

    @Test func emptySelectionReturnsNoURLs() {
        let preview = QuickLookSelectionResolver.resolve(
            orderedIDs: ["a", "b"],
            fileURLsByID: urlsByID(["a", "b"]),
            selectedIDs: [],
            anchorID: "a"
        )
        #expect(preview.fileURLs.isEmpty)
        #expect(preview.startIndex == 0)
    }
}
