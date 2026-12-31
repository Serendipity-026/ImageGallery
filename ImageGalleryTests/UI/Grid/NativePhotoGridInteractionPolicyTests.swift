import AppKit
import Testing
@testable import ImageGallery

struct NativePhotoGridInteractionPolicyTests {
    @Test func browsingRestorationOnlyChecksTheCurrentScopeCandidate() {
        let legacy = UUID(), stored = UUID()
        var checked: [UUID] = []
        func restore(_ value: String?, hasContexts: Bool) -> String? {
            BrowsingAnchorRestorationPolicy.restoredAnchor(
                storedAnchor: value, legacyAnchor: legacy.uuidString, hasStoredContexts: hasContexts,
                isVisible: { checked.append($0); return $0 == legacy }
            )
        }
        #expect(restore(nil, hasContexts: true) == nil)
        #expect(restore("invalid", hasContexts: true) == nil)
        #expect(checked.isEmpty)
        #expect(restore(stored.uuidString, hasContexts: true) == nil)
        #expect(restore(nil, hasContexts: false) == legacy.uuidString)
        #expect(checked == [stored, legacy])
    }

    @Test func prefetchStartsAtNearestRowAndClampsJumps() {
        let plan = NativeGridPrefetchPolicy.indices
        #expect(plan(20, 35, 100, 4, 12, 160) == Array(36...43))
        #expect(plan(20, 35, 100, 4, -12, 160) == Array((12...19).reversed()))
        #expect(plan(20, 35, 100, 4, -900, 160) == [19, 18, 17, 16])
        #expect(plan(20, 35, 100, 24, 1, 160).count == 12)
        #expect(plan(1, 16, 100, 4, -1, 160) == [0])
        #expect(plan(20, 35, 37, 4, 1, 160) == [36])
        #expect(plan(20, 35, 12, 4, 1, 160).isEmpty)
        #expect(plan(0, 0, 0, 4, -1, 160).isEmpty)
    }

    @MainActor
    @Test func failedPromotionKeepsPreviewAndReuseClearsIt() async {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).jpg")
        let photo = Photo(filename: "missing.jpg", fileURL: url, fileSize: 1, width: 20, height: 20)
        let item = NativePhotoCollectionItem()
        _ = item.view
        let preview = NSImage(size: NSSize(width: 20, height: 20))
        ThumbnailCache.shared.set(preview, url: url, maxPixelSize: 256)
        defer { ThumbnailCache.shared.invalidate(url: url) }
        item.apply(photo: photo, configuration: .init(
            cornerRadius: 8, showFilename: false, showKindBadges: true, showImageKindBadges: false,
            thumbnailCacheQuality: .medium, thumbnailRefreshToken: 0, isUnavailable: false,
            contextMenuActions: .disabled, onOpen: { _ in }, onRelink: { _ in }
        ))
        #expect(item.displayedThumbnailImage === preview)
        await item.imageTask?.value
        #expect(item.displayedThumbnailImage === preview)
        item.prepareForReuse()
        #expect(item.displayedThumbnailImage == nil)
    }

    @MainActor
    @Test func reusedRatingControlsFollowTheNewFileAndLayoutTracksFocus() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).jpg")
        let a = Photo(filename: "a.jpg", fileURL: url, fileSize: 1, width: 40, height: 20)
        let b = Photo(filename: "b.jpg", fileURL: url, fileSize: 1, width: 40, height: 20)
        let item = NativePhotoCollectionItem()
        _ = item.view
        item.thumbnailCanvasView.frame = CGRect(x: 0, y: 0, width: 160, height: 160)
        let config = NativePhotoCollectionItem.Configuration(
            cornerRadius: 8, showFilename: true, showKindBadges: true, showImageKindBadges: false,
            thumbnailCacheQuality: .medium, thumbnailRefreshToken: 0, isUnavailable: false,
            contextMenuActions: .disabled, onOpen: { _ in }, onRelink: { _ in }
        )
        defer { item.prepareForReuse() }
        item.apply(photo: a, configuration: config)
        let icon = item.ratingButtons[0].image
        item.thumbnailCanvasView.alphaValue = 0
        item.prepareForReuse()
        #expect(item.thumbnailCanvasView.alphaValue == 1)
        #expect(item.lastLayout == nil)
        item.apply(photo: b, configuration: config)
        #expect(item.ratingButtons[0].image === icon)
        #expect(item.ratingButtons[0].accessibilityLabel()?.contains("b.jpg") == true)
        #expect(item.ratingButtons[0].accessibilityIdentifier() == "photoRating-\(b.id.uuidString)-1")
        #expect(item.filenameLabel.stringValue == b.filename)
        let layout = item.lastLayout
        b.rating = 3
        item.apply(photo: b, configuration: config)
        #expect(item.ratingCompactButton.attributedTitle.string == "3★")
        #expect(item.lastLayout == layout)
        item.setKeyboardFocused(true)
        #expect(item.focusRingView.frame == item.thumbnailView.frame)
        item.isSelected = true
        #expect(item.focusRingView.frame.width < item.thumbnailView.frame.width)
        item.thumbnailCanvasView.frame.size = CGSize(width: 80, height: 80)
        item.layoutPhotoContent()
        #expect(!item.ratingCompactButton.isHidden)
        #expect(item.ratingButtons[0].isHidden)
    }

    @Test func surroundingCacheReadsAreBoundedAndExcludePrimaryRows() {
        let ids = (0..<120).map { _ in UUID() }
        let surrounding = NativePhotoGridPageTransitionPolicy.cachedSurroundingIDs
        #expect(surrounding(ids, ids[0..<25], 20, 512) == Array(ids[25..<60]))
        #expect(surrounding(ids, ids[95..<120], 20, 512) == Array(ids[60..<95].reversed()))
        let middle = surrounding(ids, ids[40..<65], 20, 512)
        #expect(middle.count == 35)
        #expect(Set(middle).isDisjoint(with: ids[40..<65]))
        #expect(surrounding(ids, ids[0..<8], 20, 1024).isEmpty)
        #expect(surrounding(ids, ids[85..<117], 60, 256).count == 28)
    }

    @Test func stagedPageCoversVisibleRowsAndKeepsTheRestoredItemInBudget() {
        let ids = (0..<100).map { _ in UUID() }
        let page = NativePhotoGridPageTransitionPolicy.transitionIDs
        #expect(page(ids, ids[4], 0...19, 5, 512) == ids.prefix(25))
        #expect(page(ids, ids[54], 0...19, 5, 512) == ids[35..<60])
        #expect(page(ids, ids[42], 40...59, 5, 512) == ids[40..<65])
        #expect(page(ids, ids.last, 0...19, 5, 512) == ids.suffix(25))
        #expect(page(ids, nil, nil, 5, 512) == ids.prefix(8))
        #expect(page(ids, nil, 0...79, 20, 256).count == 32)
        let large = page(ids, ids[48], 0...59, 12, 1024)
        #expect(large.count == 8)
        #expect(large.contains(ids[48]))
        #expect(page([], nil, 0...19, 5, 512).isEmpty)
    }

    @Test func initialThumbnailBatchTracksViewportAndStaysBounded() {
        let ids = (0..<40).map { _ in UUID() }
        let batch = NativePhotoGridPageTransitionPolicy.viewportIDs
        #expect(batch([], nil).isEmpty)
        #expect(batch(ids, nil) == ids.prefix(8))
        #expect(batch(ids, UUID()) == ids.prefix(8))
        #expect(batch(ids, ids[20]) == ids[20..<28])
        #expect(batch(ids, ids.last) == ids.suffix(8))
        #expect(batch(Array(ids.prefix(3)), ids[2]) == ids.prefix(3))
    }

    @Test func metadataFollowsTheActualPhotoAndKeepsFilenameBelowStars() {
        let image = CGRect(x: 15, y: 40, width: 180, height: 90)
        let rated = NativePhotoContentGeometry.metadataFrames(imageFrame: image, showsRating: true)
        #expect(rated.rating.minY == image.maxY + 3)
        #expect(rated.filename.minY == rated.rating.maxY)
        #expect(rated.filename.midX == image.midX)
        let unrated = NativePhotoContentGeometry.metadataFrames(imageFrame: image, showsRating: false)
        #expect(unrated.filename.minY == image.maxY + 3)
    }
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
            showKindBadges: true,
            showImageKindBadges: false,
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
            showKindBadges: true,
            showImageKindBadges: false,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 0,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )
        let unchanged = NativePhotoGridVisibleItemPresentation(
            cornerRadius: 8,
            showFilename: false,
            showKindBadges: true,
            showImageKindBadges: false,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 0,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )
        let refreshedPhoto = NativePhotoGridVisibleItemPresentation(
            cornerRadius: 8,
            showFilename: false,
            showKindBadges: true,
            showImageKindBadges: false,
            thumbnailCacheQuality: .medium,
            thumbnailRefreshRevision: 1,
            unavailablePhotoIDs: [],
            contextMenuAlbums: []
        )

        #expect(baseline == unchanged)
        #expect(baseline != refreshedPhoto)
    }

    @MainActor
    @Test func supersededWarmupCannotReplaceTheInstalledGrid() {
        let grid = NativePhotosCollectionGrid.Coordinator()
        let photo = Photo(filename: "a.jpg", fileURL: URL(fileURLWithPath: "/tmp/a.jpg"), fileSize: 1, width: 1, height: 1)
        let replacement = Photo(filename: "b.jpg", fileURL: URL(fileURLWithPath: "/tmp/b.jpg"), fileSize: 1, width: 1, height: 1)
        replacement.id = photo.id
        grid.install(dataMap: NativePhotoGridDataMap(photos: [photo]), revision: 1)
        #expect(grid.alreadyDisplays([photo]))
        #expect(!grid.alreadyDisplays([replacement]))
        #expect(!grid.alreadyDisplays([]))
        let task = Task<Void, Never> {}
        grid.pageTransitionTask = task
        grid.pendingTransitionRevision = 2
        #expect(!grid.acceptPageUpdate(revision: 2))
        #expect(!task.isCancelled)
        #expect(grid.acceptPageUpdate(revision: 3))
        #expect(task.isCancelled)
        grid.finishPageTransition(dataMap: NativePhotoGridDataMap(photos: [replacement]), revision: 2,
                                  presentation: NativePhotoGridPresentation())
        #expect(grid.alreadyDisplays([photo]))
        #expect(grid.pendingTransitionRevision == nil)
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
    @Test func sparseFirstRowStaysLeadingAlignedWithoutChangingItsColumnPolicy() throws {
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
            sectionInset: NativePhotoGridMetrics.sectionInset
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
        // A short library keeps the same left edge as a full one: scan order
        // starts at the leading inset and never re-centers the first row.
        #expect(abs(first.minX - 20) < 0.5)
        #expect(first.minX == CollectionOverviewLayout.contentInset)
        #expect(layout.sectionInset.right == first.minX)
        #expect(abs(second.minX - (first.minX + layout.itemSize.width + 8)) < 0.5)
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
            sectionInset: NativePhotoGridMetrics.sectionInset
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
        #expect(layout.visibleRange(in: firstFrame) == 0...(columns - 1))
        #expect(layout.visibleRange(in: secondRowFrame)?.lowerBound == columns)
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

    @Test func keyboardNavigationStepsHorizontallyByOneItem() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        #expect(policy.targetIndex(from: 4, keyCode: policy.keyLeft,
                                   columnCount: 4, itemCount: 20) == 3)
        #expect(policy.targetIndex(from: 4, keyCode: policy.keyRight,
                                   columnCount: 4, itemCount: 20) == 5)
    }

    @Test func keyboardNavigationStepsVerticallyByOneRow() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        #expect(policy.targetIndex(from: 5, keyCode: policy.keyUp,
                                   columnCount: 4, itemCount: 20) == 1)
        #expect(policy.targetIndex(from: 5, keyCode: policy.keyDown,
                                   columnCount: 4, itemCount: 20) == 9)
    }

    @Test func keyboardNavigationJumpsToEdgesAndClampsAtBounds() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        #expect(policy.targetIndex(from: 7, keyCode: policy.keyHome,
                                   columnCount: 4, itemCount: 20) == 0)
        #expect(policy.targetIndex(from: 7, keyCode: policy.keyEnd,
                                   columnCount: 4, itemCount: 20) == 19)
        // Clamped, never wrapped or escaping the collection.
        #expect(policy.targetIndex(from: 0, keyCode: policy.keyLeft,
                                   columnCount: 4, itemCount: 20) == 0)
        #expect(policy.targetIndex(from: 19, keyCode: policy.keyRight,
                                   columnCount: 4, itemCount: 20) == 19)
        #expect(policy.targetIndex(from: 1, keyCode: policy.keyUp,
                                   columnCount: 4, itemCount: 20) == 0)
        #expect(policy.targetIndex(from: 18, keyCode: policy.keyDown,
                                   columnCount: 4, itemCount: 20) == 19)
    }

    @Test func keyboardNavigationEntersAtAnEdgeWithoutAnchor() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        // Empty focus and empty selection: the first press enters at the first
        // item, matching the list, rather than being swallowed.
        #expect(policy.targetIndex(from: nil, keyCode: policy.keyRight,
                                   columnCount: 4, itemCount: 20) == 0)
        #expect(policy.targetIndex(from: nil, keyCode: policy.keyDown,
                                   columnCount: 4, itemCount: 20) == 0)
        #expect(policy.targetIndex(from: nil, keyCode: policy.keyEnd,
                                   columnCount: 4, itemCount: 20) == 19)
        // A stale out-of-range anchor re-enters instead of trapping input.
        #expect(policy.targetIndex(from: 20, keyCode: policy.keyRight,
                                   columnCount: 4, itemCount: 20) == 0)
    }

    @Test func keyboardNavigationIgnoresUnknownKeysAndEmptyCollection() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        #expect(policy.targetIndex(from: 3, keyCode: 121,
                                   columnCount: 4, itemCount: 20) == nil)
        #expect(policy.targetIndex(from: 3, keyCode: policy.keyRight,
                                   columnCount: 4, itemCount: 0) == nil)
        // PageUp (116) and PageDown (121) keep AppKit's native paging.
        #expect(!policy.isDirectional(116))
        #expect(!policy.isDirectional(121))
        #expect(policy.isDirectional(policy.keyDown))
        #expect(policy.isDirectional(policy.keyEnd))
    }

    @Test func directionalNavigationBacksOffWhenModifiersAreHeld() {
        let policy = NativePhotoGridKeyboardNavigationPolicy.self
        #expect(policy.shouldNavigate(keyCode: policy.keyRight, modifiers: []))
        // Shift+Arrow is AppKit's native range extension.
        #expect(!policy.shouldNavigate(keyCode: policy.keyRight, modifiers: [.shift]))
        #expect(!policy.shouldNavigate(keyCode: policy.keyDown, modifiers: [.command]))
        #expect(!policy.shouldNavigate(keyCode: policy.keyDown, modifiers: [.option]))
        #expect(!policy.shouldNavigate(keyCode: policy.keyUp, modifiers: [.control]))
        #expect(!policy.shouldNavigate(keyCode: policy.keyLeft, modifiers: [.shift, .command]))
        // Fn+Left/Fn+Right arrive as Home/End carrying .function/.numericPad;
        // those must still drive grid navigation.
        #expect(policy.shouldNavigate(keyCode: policy.keyHome, modifiers: [.function]))
        #expect(policy.shouldNavigate(keyCode: policy.keyEnd, modifiers: [.function, .numericPad]))
        // Non-directional keys never belong to this policy.
        #expect(!policy.shouldNavigate(keyCode: 49, modifiers: []))
        #expect(!policy.shouldNavigate(keyCode: 116, modifiers: []))
    }

    @Test func returnOpensViewerAndSpaceDoesNothing() {
        let policy = NativePhotoGridKeyboardActivationPolicy.self
        // 36 = Return opens the full viewer; 49 = Space has no action left.
        #expect(policy.shouldOpen(keyCode: 36, modifiers: []))
        #expect(!policy.shouldOpen(keyCode: 49, modifiers: []))
        #expect(policy.shouldSwallow(keyCode: 49, modifiers: []))
        #expect(!policy.shouldSwallow(keyCode: 36, modifiers: []))
        // Swallowing space must never be read as an activation.
        #expect(!policy.shouldOpen(keyCode: 51, modifiers: []))
        #expect(!policy.shouldSwallow(keyCode: 51, modifiers: []))
    }

    @Test func activationBacksOffWhenModifiersAreHeld() {
        let policy = NativePhotoGridKeyboardActivationPolicy.self
        // Modified chords stay on the responder chain for menu commands.
        #expect(!policy.shouldOpen(keyCode: 36, modifiers: [.command]))
        #expect(!policy.shouldOpen(keyCode: 36, modifiers: [.shift]))
        #expect(!policy.shouldOpen(keyCode: 36, modifiers: [.control]))
        #expect(!policy.shouldOpen(keyCode: 36, modifiers: [.option]))
        // Space is only swallowed bare; a chord keeps its own meaning.
        #expect(!policy.shouldSwallow(keyCode: 49, modifiers: [.command]))
        #expect(!policy.shouldSwallow(keyCode: 49, modifiers: [.shift]))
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

    @Test func marqueeIsWhiteInDarkAppearanceAndLabelInLight() {
        // The live drag box is a neutral highlight so an in-progress gesture
        // never reads as a different state than the photos it selects.
        #expect(NativePhotoGridMarqueeStyle.color(isDarkAppearance: true) == .white)
        #expect(NativePhotoGridMarqueeStyle.color(isDarkAppearance: false) == .black)
        #expect(NativePhotoGridMarqueeStyle.fillAlpha > 0)
        #expect(NativePhotoGridMarqueeStyle.fillAlpha < NativePhotoGridMarqueeStyle.strokeAlpha)
        #expect(NativePhotoGridMarqueeStyle.strokeAlpha <= 1)
    }

    @Test func selectionRingReusesTheMarqueeHighlight() {
        // A marquee-selected photo and a clicked photo must carry the same
        // border: one neutral highlight, not accent blue for one and white for
        // the other.
        #expect(NativePhotoGridHighlightStyle.color(isDarkAppearance: true) == .white)
        #expect(NativePhotoGridHighlightStyle.color(isDarkAppearance: false) == .black)
        #expect(
            NativePhotoGridHighlightStyle.color(isDarkAppearance: true) ==
                NativePhotoGridMarqueeStyle.color(isDarkAppearance: true)
        )
        #expect(
            NativePhotoGridHighlightStyle.color(isDarkAppearance: false) ==
                NativePhotoGridMarqueeStyle.color(isDarkAppearance: false)
        )
    }

    @Test func focusContrastRingInvertsTheHighlightPolarity() {
        // A white focus ring inside a white selection ring would be invisible.
        #expect(NativePhotoGridHighlightStyle.focusContrastColor(isDarkAppearance: true) == .black)
        #expect(NativePhotoGridHighlightStyle.focusContrastColor(isDarkAppearance: false) == .white)
    }

    @Test func deleteKeyResolvesToTheGridSelectionCommand() {
        // ⌫ and ⌦ carry the delete command. The grid owns the responder chain
        // after a click, so these two key codes must be recognised here or the
        // confirmation dialog never opens.
        #expect(NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: []))
        #expect(NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 117, modifiers: []))
        // Function/numeric-pad bits come along with the forward-delete key on
        // full-size keyboards and must not disqualify the command.
        #expect(
            NativePhotoGridDeleteKeyPolicy.shouldDelete(
                keyCode: 117,
                modifiers: [.function, .numericPad]
            )
        )
        // Every other chord stays on the normal responder path.
        #expect(!NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: [.command]))
        #expect(!NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: [.option]))
        #expect(!NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: [.control]))
        #expect(!NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 36, modifiers: []))
        #expect(!NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 49, modifiers: []))
        // Shift-Delete still deletes, and synthesized events routinely carry
        // caps lock or the function bit, so neither may disqualify the key.
        #expect(NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: [.shift]))
        #expect(NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 51, modifiers: [.capsLock]))
        #expect(NativePhotoGridDeleteKeyPolicy.shouldDelete(keyCode: 117, modifiers: [.numericPad]))
    }
}
