import AppKit
import Testing
@testable import ImageGallery

struct NativePhotoGridInteractionPolicyTests {
    @MainActor
    @Test func renderedCellStateTracksOnlyVisiblePhotoContent() {
        let photo = Photo(
            filename: "visible-state.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/visible-state.jpg"),
            fileSize: 1_024,
            width: 800,
            height: 600
        )
        let configuration = NativePhotoCollectionItem.Configuration(
            cornerRadius: 8,
            showFilename: false,
            showRatingBadge: true,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshToken: 0,
            isUnavailable: false,
            contextMenuActions: .disabled,
            onOpen: { _ in },
            onRelink: { _ in }
        )
        let baseline = NativePhotoCellRenderedState(
            photo: photo,
            configuration: configuration
        )
        let unchanged = NativePhotoCellRenderedState(
            photo: photo,
            configuration: configuration
        )
        photo.rating = 4
        let updatedRating = NativePhotoCellRenderedState(
            photo: photo,
            configuration: configuration
        )

        #expect(baseline == unchanged)
        #expect(baseline != updatedRating)
    }

    @MainActor
    @Test func visibleItemPresentationChangesOnlyForCellRelevantInputs() {
        let baseline = NativePhotoGridVisibleItemPresentation(
            cornerRadius: 8,
            showFilename: false,
            showRatingBadge: true,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 0,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )
        let unchanged = NativePhotoGridVisibleItemPresentation(
            cornerRadius: 8,
            showFilename: false,
            showRatingBadge: true,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 0,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )
        let refreshedPhoto = NativePhotoGridVisibleItemPresentation(
            cornerRadius: 8,
            showFilename: false,
            showRatingBadge: true,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 1,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )

        #expect(baseline == unchanged)
        #expect(baseline != refreshedPhoto)
    }

    @MainActor
    @Test func gridDataMapPreservesSnapshotOrderAndIndexes() throws {
        let photos = (0..<128).map { index in
            Photo(
                filename: "map-\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/map-\(index).jpg"),
                fileSize: 1_024,
                width: 800,
                height: 600
            )
        }
        let map = NativePhotoGridDataMap(photos: photos)

        #expect(map.orderedIDs == photos.map(\.id))
        #expect(map.photosByID.count == photos.count)
        for (index, photo) in photos.enumerated() {
            #expect(map.photosByID[photo.id] === photo)
            #expect(map.orderedIDs[index] == photo.id)
        }
    }

    @MainActor
    @Test func sparseFirstRowIsCenteredWithoutChangingItsColumnPolicy() throws {
        let layout = NativePhotoGridFlowLayout()
        let collectionView = NSCollectionView(
            frame: NSRect(x: 0, y: 0, width: 960, height: 500)
        )
        collectionView.collectionViewLayout = layout
        layout.updateGridMetrics(
            preferredCellWidth: 100,
            minimumCellWidth: 80,
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemCount(2)
        layout.prepare()

        let first = try #require(
            layout.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))
        ).frame
        let second = try #require(
            layout.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))
        ).frame

        #expect(layout.resolvedColumnCount ?? 0 > 2)
        #expect(abs((first.minX + second.maxX) / 2 - collectionView.bounds.midX) < 1)
    }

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

    @Test func dragFromThumbnailStartsMarqueeOnlyPastSlopThreshold() {
        let origin = NSPoint(x: 100, y: 100)
        let threshold = NativePhotoGridDragStartPolicy.dragThreshold

        // Sub-threshold movement stays a click (single/double click intact).
        #expect(!NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: 100, y: 100)
        ))
        #expect(!NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: 100 + threshold - 0.5, y: 100)
        ))

        // Reaching the threshold in any direction becomes a marquee drag.
        #expect(NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: 100 + threshold, y: 100)
        ))
        #expect(NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: 100 - threshold, y: 100)
        ))
        #expect(NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: 100, y: 100 + threshold)
        ))
    }

    @Test func dragThresholdUsesEuclideanDistanceNotSingleAxis() {
        let origin = NSPoint(x: 0, y: 0)
        let threshold = NativePhotoGridDragStartPolicy.dragThreshold
        // Neither axis alone reaches the threshold, but the diagonal does.
        let axis = threshold * 0.8
        #expect(!NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: axis, y: 0)
        ))
        #expect(NativePhotoGridDragStartPolicy.shouldStartMarquee(
            from: origin, to: NSPoint(x: axis, y: axis)
        ))
    }
}
