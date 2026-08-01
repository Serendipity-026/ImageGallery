import AppKit
import SwiftUI

/// Finder-style, reusable collection grid for the library's primary browsing
/// surface. SwiftUI owns its data and selection; AppKit owns the high-frequency
/// resize, reuse and pointer-selection work.
struct NativePhotosCollectionGrid: NSViewRepresentable {
    let layoutState: NativePhotoGridLayoutState
    let photos: [Photo]
    @Binding var selection: SelectionState
    let thumbnailSize: Double
    let spacing: Double
    let cornerRadius: Double
    let showFilename: Bool
    let showRatingBadge: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshTokens: [UUID: UInt]
    let thumbnailRefreshRevision: UInt
    let visiblePhotosRevision: UInt
    let unavailablePhotoIDs: Set<UUID>
    let keyboardFocusedPhotoID: UUID?
    let onKeyboardFocusChange: (UUID?) -> Void
    @Binding var isDropTargeted: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onDoubleTap: (Photo) -> Void
    let contextMenuActions: NativePhotoContextMenuActions
    let onRelink: (Photo) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: layoutState)

        let collectionView = NativePhotoCollectionView()
        collectionView.collectionViewLayout = layout
        collectionView.autoresizingMask = [.width]
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = true
        collectionView.register(NativePhotoCollectionItem.self, forItemWithIdentifier: NativePhotoCollectionItem.identifier)
        // Exported photos are references to existing files. Finder must copy
        // them; a drag must never mutate or move the library's source files.
        collectionView.setDraggingSourceOperationMask(.copy, forLocal: false)
        collectionView.registerForDraggedTypes([.fileURL])

        let scrollView = NativePhotoGridScrollView()
        scrollView.setAccessibilityIdentifier("nativePhotoGrid")
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = NSScroller.preferredScrollerStyle == .overlay
        scrollView.scrollerStyle = NSScroller.preferredScrollerStyle
        scrollView.documentView = collectionView

        context.coordinator.install(on: collectionView, layout: layout)
        context.coordinator.update(from: self)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let collectionView = scrollView.documentView as? NSCollectionView,
              let layout = collectionView.collectionViewLayout as? NativePhotoGridFlowLayout else {
            return
        }
        layout.attach(state: layoutState)
        context.coordinator.install(on: collectionView, layout: layout)
        context.coordinator.update(from: self)
    }

    @MainActor
    final class Coordinator: NSObject, NSCollectionViewDelegate {
        private enum Section: Hashable {
            case library
        }

        private weak var collectionView: NSCollectionView?
        private weak var layout: NativePhotoGridFlowLayout?
        private var dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        private var photosByID: [UUID: Photo] = [:]
        private var orderedIDs: [UUID] = []
        private var indexByID: [UUID: Int] = [:]
        private var mappedVisiblePhotosRevision: UInt?
        private var presentation = Presentation()
        private var selectedIDs: Set<UUID> = []
        private var keyboardFocusedID: UUID?
        private var isSynchronizingSelection = false
        private var onSelectionChange: ((SelectionState) -> Void)?
        private var onKeyboardFocusChange: ((UUID?) -> Void)?
        private var onDoubleTap: ((Photo) -> Void)?
        private var onDrop: (([NSItemProvider]) -> Bool)?
        private var isDropTargeted: Binding<Bool>?

        fileprivate func install(on collectionView: NSCollectionView, layout: NativePhotoGridFlowLayout) {
            guard self.collectionView !== collectionView else { return }
            self.collectionView = collectionView
            self.layout = layout
            collectionView.delegate = self
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(accessibilityDisplayPreferencesDidChange),
                name: .imageGalleryAccessibilityDisplayPreferencesDidChange,
                object: nil
            )
            if let collectionView = collectionView as? NativePhotoCollectionView {
                collectionView.onDoubleClick = { [weak self] indexPath in
                    self?.handleDoubleClick(at: indexPath)
                }
                collectionView.onKeyboardFocusChanged = { [weak self] indexPath in
                    self?.handleKeyboardFocusChange(at: indexPath)
                }
                collectionView.onSelectionCommitted = { [weak self] indexPath in
                    self?.publishNativeSelection(preferredIndexPath: indexPath)
                }
            }

            dataSource = NSCollectionViewDiffableDataSource<Section, UUID>(collectionView: collectionView) { [weak self] collectionView, indexPath, identifier in
                guard let self,
                      let photo = self.photosByID[identifier],
                      let item = collectionView.makeItem(
                        withIdentifier: NativePhotoCollectionItem.identifier,
                        for: indexPath
                      ) as? NativePhotoCollectionItem else {
                    return nil
                }
                item.apply(
                    photo: photo,
                    configuration: self.itemConfiguration(for: photo)
                )
                item.setKeyboardFocused(identifier == self.keyboardFocusedID)
                return item
            }
        }

        func update(from view: NativePhotosCollectionGrid) {
            let selection = view.$selection
            onSelectionChange = { selection.wrappedValue = $0 }
            onKeyboardFocusChange = view.onKeyboardFocusChange
            onDoubleTap = view.onDoubleTap
            onDrop = view.onDrop
            isDropTargeted = view.$isDropTargeted
            selectedIDs = view.selection.selectedIDs
            keyboardFocusedID = view.keyboardFocusedPhotoID

            let photosChanged = mappedVisiblePhotosRevision != view.visiblePhotosRevision
            if photosChanged {
                let mapSignpost = PerformanceSignposts.beginGridDataMapBuild()
                orderedIDs = view.photos.map(\.id)
                photosByID = Dictionary(uniqueKeysWithValues: view.photos.map { ($0.id, $0) })
                indexByID = Dictionary(uniqueKeysWithValues: orderedIDs.enumerated().map { ($0.element, $0.offset) })
                mappedVisiblePhotosRevision = view.visiblePhotosRevision
                PerformanceSignposts.endGridDataMapBuild(mapSignpost)
            }
            presentation = Presentation(
                thumbnailSize: CGFloat(view.thumbnailSize),
                spacing: CGFloat(view.spacing),
                cornerRadius: CGFloat(view.cornerRadius),
                showFilename: view.showFilename,
                showRatingBadge: view.showRatingBadge,
                thumbnailCacheQuality: view.thumbnailCacheQuality,
                thumbnailRefreshTokens: view.thumbnailRefreshTokens,
                unavailablePhotoIDs: view.unavailablePhotoIDs,
                contextMenuActions: view.contextMenuActions,
                onOpen: view.onDoubleTap,
                onRelink: view.onRelink
            )
            configureLayout()
            layout?.updateItemCount(orderedIDs.count)

            guard let dataSource else { return }
            if photosChanged, dataSource.snapshot().itemIdentifiers != orderedIDs {
                var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
                snapshot.appendSections([.library])
                snapshot.appendItems(orderedIDs, toSection: .library)
                let signpost = PerformanceSignposts.beginGridSnapshotApply()
                dataSource.apply(snapshot, animatingDifferences: false)
                PerformanceSignposts.endGridSnapshotApply(signpost)
            } else {
                refreshVisibleItems()
            }
            synchronizeSelection()
        }

        private func configureLayout() {
            guard let layout else { return }
            let cellSize = ThumbnailSizingPolicy.clamp(presentation.thumbnailSize)
            let spacing = max(2, min(18, presentation.spacing))
            let labelHeight: CGFloat = presentation.showFilename ? 21 : 0
            let sectionInset = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
            let emergencyMinimumCellWidth = NativePhotoGridMetrics.emergencyMinimumCellWidth(
                preferredCellWidth: cellSize,
                spacing: spacing,
                horizontalInsets: sectionInset.left + sectionInset.right,
                minimumDetailWidth: LayoutMetrics.mainContentMinWidth,
                maximumSidebarWidth: PhotosSidebarWidthPolicy.maximum
            )
            layout.updateGridMetrics(
                preferredCellWidth: cellSize,
                minimumCellWidth: emergencyMinimumCellWidth,
                labelHeight: labelHeight,
                spacing: spacing,
                sectionInset: sectionInset
            )
        }

        private func refreshVisibleItems() {
            guard let collectionView else { return }
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem,
                      let photoID = item.representedPhotoID,
                      let photo = photosByID[photoID] else { continue }
                item.apply(photo: photo, configuration: itemConfiguration(for: photo))
                item.setKeyboardFocused(photoID == keyboardFocusedID)
            }
        }

        @objc private func accessibilityDisplayPreferencesDidChange() {
            refreshVisibleItems()
        }

        private func itemConfiguration(for photo: Photo) -> NativePhotoCollectionItem.Configuration {
            NativePhotoCollectionItem.Configuration(
                cornerRadius: presentation.cornerRadius,
                showFilename: presentation.showFilename,
                showRatingBadge: presentation.showRatingBadge,
                thumbnailCacheQuality: presentation.thumbnailCacheQuality,
                thumbnailRefreshToken: presentation.thumbnailRefreshTokens[photo.id, default: 0],
                isUnavailable: presentation.unavailablePhotoIDs.contains(photo.id),
                contextMenuActions: presentation.contextMenuActions,
                onOpen: presentation.onOpen,
                onRelink: presentation.onRelink
            )
        }

        private func synchronizeSelection() {
            guard let collectionView else { return }
            let indexPaths = Set(selectedIDs.compactMap { id in
                indexByID[id].map { IndexPath(item: $0, section: 0) }
            })
            guard collectionView.selectionIndexPaths != indexPaths else { return }
            isSynchronizingSelection = true
            collectionView.selectionIndexPaths = indexPaths
            isSynchronizingSelection = false
            if indexPaths.count == 1 {
                collectionView.scrollToItems(at: indexPaths, scrollPosition: .nearestVerticalEdge)
            }
        }

        private func handleDoubleClick(at indexPath: IndexPath) {
            guard orderedIDs.indices.contains(indexPath.item),
                  let photo = photosByID[orderedIDs[indexPath.item]] else {
                return
            }
            onDoubleTap?(photo)
        }

        private func handleKeyboardFocusChange(at indexPath: IndexPath?) {
            keyboardFocusedID = indexPath.flatMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            }
            onKeyboardFocusChange?(keyboardFocusedID)
            guard let collectionView else { return }
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem else { continue }
                item.setKeyboardFocused(item.representedPhotoID == keyboardFocusedID)
            }
        }

        func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
            let isPointerSelection = (collectionView as? NativePhotoCollectionView)?
                .consumePendingPointerSelection(in: indexPaths) ?? false
            if !isSynchronizingSelection, !isPointerSelection {
                handleKeyboardFocusChange(at: collectionView.selectionIndexPaths.first)
            }
            publishNativeSelection(preferredIndexPath: nil)
        }

        func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
            publishNativeSelection(preferredIndexPath: nil)
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            pasteboardWriterForItemAt indexPath: IndexPath
        ) -> NSPasteboardWriting? {
            guard orderedIDs.indices.contains(indexPath.item),
                  let photo = photosByID[orderedIDs[indexPath.item]] else { return nil }
            return NativePhotoFileDragWriter.make(
                fileURL: photo.fileURL,
                isUnavailable: presentation.unavailablePhotoIDs.contains(photo.id)
            )
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            draggingSession session: NSDraggingSession,
            willBeginAt screenPoint: NSPoint,
            forItemsAt indexPaths: Set<IndexPath>
        ) {
            session.draggingFormation = indexPaths.count > 1 ? .pile : .none
            session.animatesToStartingPositionsOnCancelOrFail = true
        }

        private func publishNativeSelection(preferredIndexPath: IndexPath?) {
            guard !isSynchronizingSelection, let collectionView else { return }
            let selected = Set(collectionView.selectionIndexPaths.compactMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            })
            let preferredID = preferredIndexPath.flatMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            }
            let singleID = selected.count == 1 ? selected.first : nil
            onSelectionChange?(SelectionState(
                selectedIDs: selected,
                lastSelectedID: preferredID ?? singleID,
                selectedPhotoID: singleID
            ))
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            validateDrop draggingInfo: NSDraggingInfo,
            proposedIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
            dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>
        ) -> NSDragOperation {
            // Do not re-import the collection view's own exported file URLs.
            guard draggingInfo.draggingSource as AnyObject? !== collectionView else {
                isDropTargeted?.wrappedValue = false
                return []
            }
            let containsFileURL = draggingInfo.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            isDropTargeted?.wrappedValue = containsFileURL
            return containsFileURL ? .copy : []
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            acceptDrop draggingInfo: NSDraggingInfo,
            indexPath: IndexPath,
            dropOperation: NSCollectionView.DropOperation
        ) -> Bool {
            defer { isDropTargeted?.wrappedValue = false }
            guard let urls = draggingInfo.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] else {
                return false
            }
            return onDrop?(urls.map { NSItemProvider(object: $0 as NSURL) }) ?? false
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            draggingSession session: NSDraggingSession,
            endedAt screenPoint: NSPoint,
            dragOperation operation: NSDragOperation
        ) {
            isDropTargeted?.wrappedValue = false
        }

        private struct Presentation {
            var thumbnailSize: CGFloat = ThumbnailSizingPolicy.defaultSize
            var spacing: CGFloat = 8
            var cornerRadius: CGFloat = 8
            var showFilename = false
            var showRatingBadge = true
            var thumbnailCacheQuality: ThumbnailCacheQuality = .defaultValue
            var thumbnailRefreshTokens: [UUID: UInt] = [:]
            var unavailablePhotoIDs: Set<UUID> = []
            var contextMenuActions = NativePhotoContextMenuActions.disabled
            var onOpen: (Photo) -> Void = { _ in }
            var onRelink: (Photo) -> Void = { _ in }
        }
    }
}

/// Keeps the visual grid density stable while a split-view sidebar animates.
/// A user-selected thumbnail size chooses the column count once. Subsequent
/// width changes resize the cells inside that count instead of allowing the
/// flow layout to drop or add a whole column at any threshold.
nonisolated enum NativePhotoGridMetrics {
    /// Returns the resize-only emergency floor that preserves the target
    /// column count across the entire supported sidebar-width range.
    ///
    /// The target count is resolved at the smallest detail width with the
    /// widest sidebar removed. We then calculate how narrow those same cells
    /// become when that sidebar is restored. A normal sidebar transition may
    /// compress cells down to this floor. The window's content minimum keeps
    /// the supported viewport usable, so resize operations never change count.
    static func emergencyMinimumCellWidth(
        preferredCellWidth: CGFloat,
        spacing: CGFloat,
        horizontalInsets: CGFloat,
        minimumDetailWidth: CGFloat,
        maximumSidebarWidth: CGFloat
    ) -> CGFloat {
        guard preferredCellWidth.isFinite,
              spacing.isFinite,
              horizontalInsets.isFinite,
              minimumDetailWidth.isFinite,
              maximumSidebarWidth.isFinite,
              preferredCellWidth > 0,
              spacing >= 0,
              minimumDetailWidth > horizontalInsets,
              maximumSidebarWidth >= 0 else {
            return 1
        }

        let sidebarHiddenUsableWidth = minimumDetailWidth
            + maximumSidebarWidth
            - horizontalInsets
        let targetColumnCount = max(
            1,
            Int((sidebarHiddenUsableWidth + spacing) / (preferredCellWidth + spacing))
        )
        let sidebarShownUsableWidth = minimumDetailWidth - horizontalInsets
        let compressedCellWidth = (
            sidebarShownUsableWidth - CGFloat(targetColumnCount - 1) * spacing
        ) / CGFloat(targetColumnCount)
        return max(1, floor(compressedCellWidth))
    }
}

nonisolated struct NativePhotoGridColumnPolicy: Equatable, Sendable {
    private(set) var columnCount: Int?

    mutating func reset() {
        columnCount = nil
    }

    mutating func applyUserZoom(_ direction: NativePhotoGridZoomDirection) {
        guard columnCount != nil else { return }
        applyUserZoomColumnDelta(direction.columnDelta)
    }

    mutating func applyUserZoomColumnDelta(_ delta: Int) {
        guard let columnCount else { return }
        self.columnCount = max(1, columnCount + delta)
    }

    mutating func resolve(
        availableWidth: CGFloat,
        preferredCellWidth: CGFloat,
        minimumCellWidth: CGFloat,
        spacing: CGFloat,
        horizontalInsets: CGFloat
    ) -> (columnCount: Int, cellWidth: CGFloat)? {
        let usableWidth = availableWidth - horizontalInsets
        guard usableWidth > 0,
              minimumCellWidth.isFinite,
              minimumCellWidth > 0 else { return nil }

        if columnCount == nil {
            columnCount = max(1, Int((usableWidth + spacing) / (preferredCellWidth + spacing)))
        }

        // Once resolved, only an explicit thumbnail zoom request may mutate
        // the count. Sidebar and window resizing redistribute the available
        // width across the same columns.
        let count = columnCount ?? 1
        // Flow layout evaluates wrapping in device-aligned coordinates. Leave
        // a sub-point safety margin by rounding down so floating-point error
        // can never push the final item onto a new row.
        let fittedWidth = floor(cellWidth(
            for: count,
            usableWidth: usableWidth,
            spacing: spacing
        ))
        return (count, max(1, fittedWidth))
    }

    private func cellWidth(for count: Int, usableWidth: CGFloat, spacing: CGFloat) -> CGFloat {
        (usableWidth - CGFloat(count - 1) * spacing) / CGFloat(count)
    }
}

/// Window-scoped, non-persistent grid state. SwiftUI owns its lifetime so a
/// NavigationSplitView transition may recreate the AppKit layout without
/// silently choosing a new column count.
@MainActor
final class NativePhotoGridLayoutState {
    var columnCount: Int?
    var preferredCellWidth: CGFloat?
    private var pendingZoomColumnDelta = 0
    private var pendingZoomTargetWidth: CGFloat?

    func requestZoom(_ direction: NativePhotoGridZoomDirection, targetWidth: CGFloat) {
        pendingZoomColumnDelta += direction.columnDelta
        pendingZoomTargetWidth = targetWidth
    }

    func consumeZoomColumnDelta(for targetWidth: CGFloat) -> Int? {
        defer { discardPendingZoom() }
        guard pendingZoomColumnDelta != 0,
              pendingZoomTargetWidth == targetWidth else { return nil }
        return pendingZoomColumnDelta
    }

    func discardPendingZoom() {
        pendingZoomColumnDelta = 0
        pendingZoomTargetWidth = nil
    }
}

nonisolated enum NativePhotoGridZoomDirection: Sendable {
    case `in`
    case out

    var columnDelta: Int {
        switch self {
        case .in: -1
        case .out: 1
        }
    }
}

/// Geometry shared by the photo content, its selection ring and badges.
/// The collection item remains the interaction target; this rect describes
/// only the pixels that are visibly occupied by an aspect-fit photo.
nonisolated enum NativePhotoContentGeometry {
    static func fittedRect(imageSize: CGSize, in bounds: CGRect) -> CGRect {
        guard imageSize.width.isFinite,
              imageSize.height.isFinite,
              imageSize.width > 0,
              imageSize.height > 0,
              bounds.width > 0,
              bounds.height > 0 else {
            return bounds
        }

        let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let width = floor(imageSize.width * scale)
        let height = floor(imageSize.height * scale)
        return CGRect(
            x: floor(bounds.midX - width / 2),
            y: floor(bounds.midY - height / 2),
            width: width,
            height: height
        )
    }
}

@MainActor
final class NativePhotoGridFlowLayout: NSCollectionViewLayout {
    private var policy = NativePhotoGridColumnPolicy()
    private var layoutState: NativePhotoGridLayoutState?
    private var preferredCellWidth: CGFloat = ThumbnailSizingPolicy.defaultSize
    private var minimumCellWidth: CGFloat = ThumbnailSizingPolicy.minimum
    private var labelHeight: CGFloat = 0
    private var effectiveColumnCount: Int?
    private var itemCount = 0
    private var preparedItemCount = 0
    private var preparedViewportSize = NSSize(width: 1, height: 1)

    private(set) var itemSize = NSSize(
        width: ThumbnailSizingPolicy.defaultSize,
        height: ThumbnailSizingPolicy.defaultSize
    )
    private(set) var minimumInteritemSpacing: CGFloat = 8
    private(set) var minimumLineSpacing: CGFloat = 8
    private(set) var sectionInset = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
    var resolvedColumnCount: Int? { effectiveColumnCount }

    func attach(state: NativePhotoGridLayoutState) {
        guard layoutState !== state else { return }
        layoutState = state
        policy = NativePhotoGridColumnPolicy(columnCount: state.columnCount)
        effectiveColumnCount = nil
    }

    func updateItemCount(_ count: Int) {
        let normalizedCount = max(0, count)
        guard itemCount != normalizedCount else { return }
        itemCount = normalizedCount
        invalidateLayout()
    }

    func updateGridMetrics(
        preferredCellWidth: CGFloat,
        minimumCellWidth: CGFloat,
        labelHeight: CGFloat,
        spacing: CGFloat,
        sectionInset: NSEdgeInsets
    ) {
        let densityChanged = self.preferredCellWidth != preferredCellWidth ||
            self.minimumCellWidth != minimumCellWidth ||
            self.minimumInteritemSpacing != spacing ||
            !self.sectionInset.matches(sectionInset)
        let metricsChanged = densityChanged ||
            self.minimumLineSpacing != spacing ||
            self.labelHeight != labelHeight
        guard metricsChanged else { return }
        self.preferredCellWidth = preferredCellWidth
        self.minimumCellWidth = minimumCellWidth
        self.labelHeight = labelHeight
        self.minimumInteritemSpacing = spacing
        self.minimumLineSpacing = spacing
        self.sectionInset = sectionInset
        let userChangedThumbnailSize = layoutState?.preferredCellWidth.map { $0 != preferredCellWidth } ?? false
        if userChangedThumbnailSize {
            if let zoomColumnDelta = layoutState?.consumeZoomColumnDelta(for: preferredCellWidth) {
                policy.applyUserZoomColumnDelta(zoomColumnDelta)
                layoutState?.columnCount = policy.columnCount
            } else {
                policy.reset()
                layoutState?.columnCount = nil
            }
        } else if let restoredCount = layoutState?.columnCount,
                  policy.columnCount != restoredCount {
            policy = NativePhotoGridColumnPolicy(columnCount: restoredCount)
        }
        layoutState?.preferredCellWidth = preferredCellWidth
        invalidateLayout()
    }

    override func prepare() {
        super.prepare()
        updateItemSizeForCurrentViewport()
        preparedItemCount = itemCount
        guard let collectionView else { return }
        if let scrollView = collectionView.enclosingScrollView {
            preparedViewportSize = scrollView.contentSize
        } else {
            preparedViewportSize = collectionView.bounds.size
        }
    }

    override var collectionViewContentSize: NSSize {
        let columns = max(1, effectiveColumnCount ?? policy.columnCount ?? 1)
        let rows = preparedItemCount == 0
            ? 0
            : Int(ceil(Double(preparedItemCount) / Double(columns)))
        let contentHeight = sectionInset.top
            + CGFloat(rows) * itemSize.height
            + CGFloat(max(0, rows - 1)) * minimumLineSpacing
            + sectionInset.bottom
        return NSSize(
            width: max(1, preparedViewportSize.width),
            height: max(preparedViewportSize.height, contentHeight)
        )
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> NSCollectionViewLayoutAttributes? {
        guard indexPath.section == 0,
              indexPath.item >= 0,
              indexPath.item < preparedItemCount else {
            return nil
        }
        let columns = max(1, effectiveColumnCount ?? policy.columnCount ?? 1)
        let row = indexPath.item / columns
        let column = indexPath.item % columns
        let attributes = NSCollectionViewLayoutAttributes(forItemWith: indexPath)
        attributes.frame = NSRect(
            x: sectionInset.left
                + CGFloat(column) * (itemSize.width + minimumInteritemSpacing),
            y: sectionInset.top
                + CGFloat(row) * (itemSize.height + minimumLineSpacing),
            width: itemSize.width,
            height: itemSize.height
        )
        return attributes
    }

    override func layoutAttributesForElements(in rect: NSRect) -> [NSCollectionViewLayoutAttributes] {
        guard preparedItemCount > 0 else { return [] }
        let columns = max(1, effectiveColumnCount ?? policy.columnCount ?? 1)
        let rowStride = itemSize.height + minimumLineSpacing
        guard rowStride > 0 else { return [] }

        let firstRow = max(
            0,
            Int(floor((rect.minY - sectionInset.top) / rowStride))
        )
        let lastRow = max(
            firstRow,
            Int(floor((rect.maxY - sectionInset.top) / rowStride))
        )
        let firstItem = min(preparedItemCount, firstRow * columns)
        let lastItem = min(preparedItemCount, (lastRow + 1) * columns)

        return (firstItem..<lastItem)
            .compactMap { item in
                layoutAttributesForItem(at: IndexPath(item: item, section: 0))
            }
            // The row calculation above is only a fast vertical candidate
            // lookup. AppKit's layout contract requires the returned elements
            // to intersect the complete two-dimensional query rectangle.
            // Without this filter, a narrow marquee selects every item in
            // every touched row.
            .filter { $0.frame.intersects(rect) }
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool {
        guard let collectionView else { return false }
        // Vertical scrolling changes only the bounds origin and must not
        // trigger a full flow-layout pass. Sidebar/window resizing changes the
        // width and is handled by the scroll view using its exact content width.
        return abs(newBounds.width - collectionView.bounds.width) >= 0.5
    }

    private func updateItemSizeForCurrentViewport() {
        guard let collectionView else { return }
        let viewportWidth = collectionView.enclosingScrollView?.contentSize.width ?? collectionView.bounds.width
        updateItemSize(forViewportWidth: viewportWidth)
    }

    @discardableResult
    func updateItemSize(forViewportWidth viewportWidth: CGFloat) -> Bool {
        guard let resolved = policy.resolve(
            availableWidth: viewportWidth,
            preferredCellWidth: preferredCellWidth,
            minimumCellWidth: minimumCellWidth,
            spacing: minimumInteritemSpacing,
            horizontalInsets: sectionInset.left + sectionInset.right
        ) else { return false }
        effectiveColumnCount = resolved.columnCount
        layoutState?.columnCount = policy.columnCount

        let newSize = NSSize(width: resolved.cellWidth, height: resolved.cellWidth + labelHeight)
        guard itemSize != newSize else { return false }
        itemSize = newSize
        return true
    }
}

private extension NSEdgeInsets {
    func matches(_ other: NSEdgeInsets) -> Bool {
        top == other.top && left == other.left && bottom == other.bottom && right == other.right
    }
}

@MainActor
private final class NativePhotoGridScrollView: NSScrollView {
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        // Keep resize updates outside `tile()`: invalidating collection layout
        // while AppKit is tiling the clip view can recursively re-enter window
        // layout during state restoration.
        updateGridItemSize(forViewportWidth: contentSize.width)
    }

    override func layout() {
        super.layout()
        updateGridItemSize(forViewportWidth: contentSize.width)
    }

    private func updateGridItemSize(forViewportWidth width: CGFloat) {
        guard let collectionView = documentView as? NSCollectionView,
              let layout = collectionView.collectionViewLayout as? NativePhotoGridFlowLayout else {
            return
        }
        if layout.updateItemSize(forViewportWidth: width) {
            layout.invalidateLayout()
        }
    }
}

@MainActor
final class NativePhotoCollectionItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("NativePhotoCollectionItem")

    struct Configuration {
        let cornerRadius: CGFloat
        let showFilename: Bool
        let showRatingBadge: Bool
        let thumbnailCacheQuality: ThumbnailCacheQuality
        let thumbnailRefreshToken: UInt
        let isUnavailable: Bool
        let contextMenuActions: NativePhotoContextMenuActions
        let onOpen: (Photo) -> Void
        let onRelink: (Photo) -> Void
    }

    private let thumbnailCanvasView = NativePhotoThumbnailCanvasView()
    private let thumbnailView = NSImageView()
    private let filenameLabel = NSTextField(labelWithString: "")
    private let badgeLabel = NSTextField(labelWithString: "")
    private let focusRingView = NativePhotoStateOverlayView()
    private let selectionBadgeView = NSImageView()
    private var imageTask: Task<Void, Never>?
    private var photo: Photo?
    private var configuration: Configuration?
    private var isShowingPlaceholder = true
    private var isKeyboardFocused = false

    var representedPhotoID: UUID? { photo?.id }
    // NSCollectionView asks its item controller for the label of the automatic
    // item AX group. Supplying that label here lets the root view stay ignored.
    @objc var accessibilityLabel: String? { photo?.filename }
    @objc var accessibilityValue: Any? { accessibilityMetadata?.value }
    @objc var accessibilityHelp: String? { accessibilityMetadata?.help }
    @objc var isAccessibilitySelected: Bool { isSelected }

    private var accessibilityMetadata: NativePhotoCellAccessibilityMetadata? {
        guard let photo, let configuration else { return nil }
        return NativePhotoCellAccessibilityMetadata(
            filename: photo.filename,
            width: photo.width,
            height: photo.height,
            rating: photo.rating,
            isFavorite: photo.isFavoriteComputed,
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable
        )
    }

    override func loadView() {
        view = NativePhotoCollectionItemView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let rootView = view as? NativePhotoCollectionItemView else { return }

        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.imageAlignment = .alignCenter
        thumbnailView.wantsLayer = true
        thumbnailView.layer?.masksToBounds = true

        focusRingView.wantsLayer = true
        focusRingView.layer?.backgroundColor = NSColor.clear.cgColor
        focusRingView.isHidden = true

        selectionBadgeView.image = NSImage(
            systemSymbolName: "checkmark.circle.fill",
            accessibilityDescription: nil
        )
        selectionBadgeView.contentTintColor = .controlAccentColor
        selectionBadgeView.symbolConfiguration = NSImage.SymbolConfiguration(
            pointSize: 18,
            weight: .semibold
        )
        selectionBadgeView.wantsLayer = true
        selectionBadgeView.layer?.shadowColor = NSColor.black.cgColor
        selectionBadgeView.layer?.shadowOpacity = 0.28
        selectionBadgeView.layer?.shadowRadius = 1
        selectionBadgeView.layer?.shadowOffset = CGSize(width: 0, height: -1)
        selectionBadgeView.isHidden = true

        filenameLabel.lineBreakMode = .byTruncatingMiddle
        filenameLabel.font = NSFont.preferredFont(forTextStyle: .caption1)
        filenameLabel.textColor = .secondaryLabelColor

        // NSCollectionViewItem uses these standard outlets to build native
        // drag image components. The preview follows the real photo frame and
        // optional filename instead of snapshotting custom cell chrome.
        imageView = thumbnailView
        textField = filenameLabel

        badgeLabel.alignment = .right
        badgeLabel.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        badgeLabel.textColor = .white
        badgeLabel.wantsLayer = true
        badgeLabel.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        badgeLabel.layer?.cornerRadius = 8
        badgeLabel.isHidden = true

        rootView.addSubview(thumbnailCanvasView)
        thumbnailCanvasView.addSubview(thumbnailView)
        thumbnailCanvasView.addSubview(focusRingView)
        thumbnailCanvasView.addSubview(selectionBadgeView)
        thumbnailCanvasView.addSubview(badgeLabel)
        rootView.addSubview(filenameLabel)
        rootView.menuProvider = { [weak self] in self?.makeContextMenu() }
        thumbnailCanvasView.translatesAutoresizingMaskIntoConstraints = false
        filenameLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            thumbnailCanvasView.topAnchor.constraint(equalTo: rootView.topAnchor),
            thumbnailCanvasView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            thumbnailCanvasView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            thumbnailCanvasView.heightAnchor.constraint(equalTo: thumbnailCanvasView.widthAnchor),
            filenameLabel.topAnchor.constraint(equalTo: thumbnailCanvasView.bottomAnchor, constant: 4),
            filenameLabel.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            filenameLabel.trailingAnchor.constraint(equalTo: rootView.trailingAnchor)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutPhotoContent()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        photo = nil
        configuration = nil
        representedObject = nil
        thumbnailView.image = nil
        thumbnailView.layer?.borderWidth = 0
        thumbnailView.alphaValue = 1
        focusRingView.isHidden = true
        selectionBadgeView.isHidden = true
        isKeyboardFocused = false
        isShowingPlaceholder = true
        badgeLabel.isHidden = true
        if let rootView = view as? NativePhotoCollectionItemView {
            rootView.setAccessibilityIdentifier(nil)
            rootView.setAccessibilityLabel(nil)
            rootView.setAccessibilityValue(nil)
            rootView.setAccessibilityHelp(nil)
            rootView.setAccessibilitySelected(false)
        }
        layoutPhotoContent()
    }

    func apply(photo: Photo, configuration: Configuration) {
        let imageRequestChanged = self.photo?.id != photo.id ||
            self.configuration?.thumbnailCacheQuality != configuration.thumbnailCacheQuality ||
            self.configuration?.thumbnailRefreshToken != configuration.thumbnailRefreshToken
        self.photo = photo
        self.configuration = configuration
        representedObject = photo.id
        if let rootView = view as? NativePhotoCollectionItemView {
            // NSCollectionView already exposes an accessibility group for each
            // item. Do not force the root view to become a second AX element.
            rootView.setAccessibilityRole(.group)
            rootView.setAccessibilityIdentifier("photoCell-\(photo.id.uuidString)")
            rootView.setAccessibilityLabel(photo.filename)
        }
        filenameLabel.stringValue = configuration.showFilename ? photo.filename : ""
        filenameLabel.isHidden = !configuration.showFilename
        updateBadge()
        updateSelectionAppearance()
        updateAccessibilityMetadata()

        guard imageRequestChanged else { return }
        imageTask?.cancel()
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)

        // A split-view transition can make AppKit recycle otherwise unchanged
        // visible items while their frames are being recomputed. Restore an
        // already-decoded thumbnail synchronously so the cell never renders a
        // placeholder frame between reuse and the async task's next turn.
        if let cachedImage = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            thumbnailView.image = cachedImage
            isShowingPlaceholder = false
            layoutPhotoContent()
            imageTask = nil
            return
        }

        isShowingPlaceholder = true
        thumbnailView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        layoutPhotoContent()
        imageTask = Task { [weak self] in
            let image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled,
                  self?.photo?.id == photoID else { return }
            self?.thumbnailView.image = image
            self?.isShowingPlaceholder = image == nil
            self?.layoutPhotoContent()
        }
    }

    override var isSelected: Bool {
        didSet {
            updateSelectionAppearance()
            updateAccessibilityMetadata()
        }
    }

    func setKeyboardFocused(_ focused: Bool) {
        guard isKeyboardFocused != focused else { return }
        isKeyboardFocused = focused
        updateSelectionAppearance()
        updateAccessibilityMetadata()
        layoutPhotoContent()
    }

    @objc func accessibilityPerformPress() -> Bool {
        guard let photo, let configuration else { return false }
        configuration.onOpen(photo)
        return true
    }

    func makeContextMenu() -> NSMenu? {
        guard let photo, let configuration else { return nil }
        let actions = configuration.contextMenuActions
        actions.prepareSelection(photo)

        let menu = NSMenu()
        menu.addItem(menuItem(Copy.contextMenuOpen, symbol: "arrow.up.forward.app", action: #selector(openPhoto(_:))))

        let favoriteTitle = actions.isSelectionFavorited() ? Copy.contextMenuUnfavorite : Copy.contextMenuFavorite
        menu.addItem(menuItem(favoriteTitle, symbol: "heart", action: #selector(toggleFavorite(_:))))
        menu.addItem(ratingMenuItem(selectedRating: actions.commonSelectionRating()))
        menu.addItem(.separator())

        menu.addItem(rotateMenuItem())
        menu.addItem(menuItem(Copy.contextMenuShare, symbol: "square.and.arrow.up", action: #selector(sharePhoto(_:))))
        menu.addItem(albumMenuItem(albums: actions.albums))
        menu.addItem(.separator())

        menu.addItem(menuItem(Copy.adjustCaptureDate, symbol: "calendar.badge.clock", action: #selector(adjustCaptureDate(_:))))
        menu.addItem(menuItem(Copy.contextMenuShowInfo, symbol: "info.circle", action: #selector(showInfo(_:))))
        menu.addItem(menuItem(Copy.revealInFinder, symbol: "folder", action: #selector(revealInFinder(_:))))
        if configuration.isUnavailable {
            menu.addItem(menuItem(Copy.relinkOriginalPhoto, symbol: "arrow.triangle.2.circlepath", action: #selector(relinkPhoto(_:))))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem(Copy.delete, symbol: "trash", action: #selector(deletePhoto(_:))))
        return menu
    }

    private func menuItem(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    private func ratingMenuItem(selectedRating: Int?) -> NSMenuItem {
        let parent = menuItem(Copy.ratingCategory, symbol: "star", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.ratingCategory)
        for rating in 0...5 {
            let title = rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating)
            let symbol = rating == 0 ? "star.slash" : "star"
            let item = menuItem(title, symbol: symbol, action: #selector(setRating(_:)))
            item.tag = rating
            item.state = selectedRating == rating ? .on : .off
            submenu.addItem(item)
        }
        parent.submenu = submenu
        return parent
    }

    private func rotateMenuItem() -> NSMenuItem {
        let parent = menuItem(Copy.contextMenuRotateSubmenu, symbol: "rotate.right", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.contextMenuRotateSubmenu)
        submenu.addItem(menuItem(Copy.contextMenuRotateLeft, symbol: "rotate.left", action: #selector(rotateLeft(_:))))
        submenu.addItem(menuItem(Copy.contextMenuRotateRight, symbol: "rotate.right", action: #selector(rotateRight(_:))))
        parent.submenu = submenu
        return parent
    }

    private func albumMenuItem(albums: [NativePhotoContextMenuAlbum]) -> NSMenuItem {
        let parent = menuItem(Copy.addToAlbum, symbol: "rectangle.stack.badge.plus", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.addToAlbum)
        for album in albums {
            let item = menuItem(album.name, symbol: album.iconName, action: #selector(toggleAlbumMembership(_:)))
            item.representedObject = album.id.uuidString
            switch album.membershipState {
            case .none: item.state = .off
            case .some: item.state = .mixed
            case .all: item.state = .on
            }
            submenu.addItem(item)
        }
        parent.submenu = submenu
        return parent
    }

    @objc private func ignoreMenuAction(_ sender: Any?) {}

    @objc private func openPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onOpen(photo)
    }

    @objc private func toggleFavorite(_ sender: Any?) {
        configuration?.contextMenuActions.favoriteSelection()
    }

    @objc private func setRating(_ sender: NSMenuItem) {
        configuration?.contextMenuActions.setSelectionRating(sender.tag)
    }

    @objc private func rotateLeft(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionLeft()
    }

    @objc private func rotateRight(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionRight()
    }

    @objc private func sharePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.shareSelection()
    }

    @objc private func toggleAlbumMembership(_ sender: NSMenuItem) {
        guard let rawID = sender.representedObject as? String,
              let folderID = UUID(uuidString: rawID) else { return }
        configuration?.contextMenuActions.setSelectionAlbumMembership(folderID, sender.state != .on)
    }

    @objc private func showInfo(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.showInfo(photo)
    }

    @objc private func adjustCaptureDate(_ sender: Any?) {
        configuration?.contextMenuActions.adjustCaptureDate()
    }

    @objc private func revealInFinder(_ sender: Any?) {
        configuration?.contextMenuActions.revealSelectionInFinder()
    }

    @objc private func relinkPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onRelink(photo)
    }

    @objc private func deletePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.deleteSelection()
    }

    private func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            badgeLabel.stringValue = " ⚠ "
            badgeLabel.layer?.backgroundColor = NSColor.systemOrange.cgColor
            badgeLabel.isHidden = false
        } else if configuration.showRatingBadge, photo.isFavoriteComputed || photo.rating > 0 {
            badgeLabel.stringValue = photo.rating > 1 ? " ★ \(photo.rating) " : " ★ "
            badgeLabel.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
        layoutPhotoContent()
    }

    private func updateSelectionAppearance() {
        guard let configuration else { return }
        let state = NativePhotoCellVisualState(
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable,
            prefersIncreasedContrast: increaseContrastOverride
        )
        thumbnailView.layer?.borderColor = NSColor.controlAccentColor.cgColor
        thumbnailView.layer?.borderWidth = state.selectionBorderWidth
        thumbnailView.alphaValue = state.imageAlpha
        selectionBadgeView.isHidden = !state.showsSelectionBadge

        switch state.focusTreatment {
        case .none:
            focusRingView.isHidden = true
        case .systemOuterRing:
            focusRingView.isHidden = false
            focusRingView.layer?.borderWidth = state.focusBorderWidth
            focusRingView.layer?.borderColor = NSColor.keyboardFocusIndicatorColor.cgColor
        case .selectedInnerContrastRing:
            focusRingView.isHidden = false
            focusRingView.layer?.borderWidth = state.focusBorderWidth
            focusRingView.layer?.borderColor = NSColor.selectedControlTextColor.cgColor
        }
    }

    private func updateAccessibilityMetadata() {
        guard let rootView = view as? NativePhotoCollectionItemView,
              let metadata = accessibilityMetadata else { return }
        // NSCollectionView owns the public item AX group. Mirroring metadata on
        // its root view keeps AppKit's synthesized group and test clients in sync.
        rootView.setAccessibilityValue(metadata.value)
        rootView.setAccessibilityHelp(metadata.help)
        rootView.setAccessibilitySelected(metadata.isSelected)
    }

    private func layoutPhotoContent() {
        let canvasBounds = thumbnailCanvasView.bounds
        guard canvasBounds.width > 0, canvasBounds.height > 0 else { return }
        let imageFrame: CGRect
        if isShowingPlaceholder {
            imageFrame = canvasBounds
        } else {
            imageFrame = NativePhotoContentGeometry.fittedRect(
                imageSize: thumbnailView.image?.size ?? .zero,
                in: canvasBounds
            )
        }

        thumbnailView.frame = imageFrame
        let requestedRadius = configuration?.cornerRadius ?? 8
        let effectiveRadius = max(0, min(requestedRadius, min(imageFrame.width, imageFrame.height) / 2))
        thumbnailView.layer?.cornerRadius = effectiveRadius

        let visualState = NativePhotoCellVisualState(
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration?.isUnavailable ?? false,
            prefersIncreasedContrast: increaseContrastOverride
        )
        switch visualState.focusTreatment {
        case .none:
            break
        case .systemOuterRing:
            focusRingView.frame = imageFrame
            focusRingView.layer?.cornerRadius = effectiveRadius
        case .selectedInnerContrastRing:
            let inset: CGFloat = 3
            focusRingView.frame = imageFrame.insetBy(dx: inset, dy: inset)
            focusRingView.layer?.cornerRadius = max(0, effectiveRadius - inset)
        }

        let selectionBadgeSize: CGFloat = 22
        selectionBadgeView.frame = CGRect(
            x: imageFrame.minX + 6,
            y: imageFrame.minY + 6,
            width: selectionBadgeSize,
            height: selectionBadgeSize
        )

        guard !badgeLabel.isHidden else { return }
        badgeLabel.sizeToFit()
        let badgeInset: CGFloat = 6
        badgeLabel.frame.origin = CGPoint(
            x: max(imageFrame.minX, imageFrame.maxX - badgeLabel.frame.width - badgeInset),
            y: imageFrame.minY + badgeInset
        )
    }
}

/// A narrow AppKit boundary for exporting one existing photo to Finder.
/// Publishing only `public.file-url` lets the destination perform the copy;
/// this object never receives a destination URL and cannot move the source.
@MainActor
final class NativePhotoFileDragWriter: NSObject, NSPasteboardWriting {
    let fileURL: URL

    private init(fileURL: URL) {
        self.fileURL = fileURL.standardizedFileURL
    }

    static func make(
        fileURL: URL,
        isUnavailable: Bool,
        fileExists: (String) -> Bool = FileManager.default.fileExists(atPath:)
    ) -> NativePhotoFileDragWriter? {
        guard fileURL.isFileURL,
              !isUnavailable,
              fileExists(fileURL.path) else { return nil }
        return NativePhotoFileDragWriter(fileURL: fileURL)
    }

    func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        [.fileURL]
    }

    func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        guard type == .fileURL else { return nil }
        return fileURL.absoluteString
    }
}

struct NativePhotoCellAccessibilityMetadata: Equatable {
    let label: String
    let value: String
    let help: String
    let isSelected: Bool

    init(
        filename: String,
        width: Int,
        height: Int,
        rating: Int,
        isFavorite: Bool,
        isSelected: Bool,
        isKeyboardFocused: Bool,
        isUnavailable: Bool
    ) {
        label = filename
        self.isSelected = isSelected
        var valueParts = [
            isSelected ? Copy.accessibilitySelected : Copy.accessibilityUnselected,
            isFavorite ? Copy.a11yPhotoFavorite : Copy.a11yPhotoNotFavorite,
            rating > 0 ? Copy.ratingStars(rating) : Copy.detailNoRating,
        ]
        if isKeyboardFocused { valueParts.append(Copy.a11yPhotoKeyboardFocused) }
        if isUnavailable { valueParts.append(Copy.a11yPhotoUnavailable) }
        value = valueParts.joined(separator: "，")

        var details = ["\(width) × \(height)"]
        if isUnavailable {
            details.append(Copy.a11yPhotoUnavailable)
        }
        details.append(Copy.a11yThumbnailCellHint)
        help = details.joined(separator: "，")
    }
}

@MainActor
private final class NativePhotoCollectionItemView: NSView {
    var menuProvider: (() -> NSMenu?)?

    override var isFlipped: Bool { true }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }

}

@MainActor
private final class NativePhotoThumbnailCanvasView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class NativePhotoStateOverlayView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
private final class NativePhotoMarqueeOverlayView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !bounds.isEmpty else { return }
        NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
        bounds.fill()
        NSColor.controlAccentColor.withAlphaComponent(0.85).setStroke()
        let outline = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        outline.lineWidth = 1
        outline.stroke()
    }
}

@MainActor
private final class NativePhotoCollectionView: NSCollectionView {
    var onDoubleClick: ((IndexPath) -> Void)?
    var onKeyboardFocusChanged: ((IndexPath?) -> Void)?
    var onSelectionCommitted: ((IndexPath?) -> Void)?
    private var pendingPointerSelectionIndexPath: IndexPath?
    private var pointerSelectionAnchorIndexPath: IndexPath?
    private var marqueeStartPoint: NSPoint?
    private var marqueeSelectionAtStart: Set<IndexPath> = []
    private var marqueeExtendsSelection = false
    private var marqueeRect: NSRect?
    private lazy var marqueeOverlayView: NativePhotoMarqueeOverlayView = {
        let overlay = NativePhotoMarqueeOverlayView(frame: .zero)
        overlay.isHidden = true
        overlay.wantsLayer = true
        overlay.layer?.zPosition = 1_000
        return overlay
    }()

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        onKeyboardFocusChanged?(nil)
        let point = convert(event.locationInWindow, from: nil)
        pendingPointerSelectionIndexPath = indexPathForItem(at: point)
        guard let clickedIndexPath = pendingPointerSelectionIndexPath else {
            pointerSelectionAnchorIndexPath = nil
            beginMarquee(at: point, event: event)
            window?.makeFirstResponder(self)
            return
        }
        if event.modifierFlags.contains(.shift),
           let anchor = pointerSelectionAnchorIndexPath,
           anchor.section == clickedIndexPath.section {
            let lower = min(anchor.item, clickedIndexPath.item)
            let upper = max(anchor.item, clickedIndexPath.item)
            selectionIndexPaths = Set(
                (lower...upper).map { IndexPath(item: $0, section: clickedIndexPath.section) }
            )
            window?.makeFirstResponder(self)
            onSelectionCommitted?(clickedIndexPath)
            return
        }
        super.mouseDown(with: event)
        // `super` may temporarily route focus through the clicked item. Make
        // the collection the final responder so subsequent native arrow-key
        // navigation has an explicit keyboard target.
        window?.makeFirstResponder(self)
        pointerSelectionAnchorIndexPath = clickedIndexPath
        onSelectionCommitted?(clickedIndexPath)
        guard event.clickCount == 2 else { return }
        onDoubleClick?(clickedIndexPath)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let marqueeStartPoint else {
            super.mouseDragged(with: event)
            return
        }
        autoscroll(with: event)
        let currentPoint = convert(event.locationInWindow, from: nil)
        updateMarquee(from: marqueeStartPoint, to: currentPoint)
    }

    override func mouseUp(with event: NSEvent) {
        guard marqueeStartPoint != nil else {
            super.mouseUp(with: event)
            return
        }
        let preferredIndexPath = selectionIndexPaths.max { $0.item < $1.item }
        pointerSelectionAnchorIndexPath = preferredIndexPath
        onSelectionCommitted?(preferredIndexPath)
        endMarquee()
    }

    private func beginMarquee(at point: NSPoint, event: NSEvent) {
        if marqueeOverlayView.superview == nil {
            addSubview(marqueeOverlayView, positioned: .above, relativeTo: nil)
        }
        marqueeStartPoint = point
        marqueeSelectionAtStart = selectionIndexPaths
        marqueeExtendsSelection = event.modifierFlags.contains(.command)
        marqueeRect = NSRect(origin: point, size: .zero)
        marqueeOverlayView.isHidden = true
        if !marqueeExtendsSelection {
            selectionIndexPaths = []
            onSelectionCommitted?(nil)
        }
    }

    private func updateMarquee(from start: NSPoint, to current: NSPoint) {
        let previousRect = marqueeRect
        let rect = NSRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
        marqueeRect = rect
        if previousRect != rect {
            marqueeOverlayView.frame = rect
            marqueeOverlayView.isHidden = rect.width < 1 || rect.height < 1
            marqueeOverlayView.needsDisplay = true
        }

        let hitIndexPaths = Set(
            collectionViewLayout?.layoutAttributesForElements(in: rect)
                .filter {
                    $0.representedElementCategory == .item &&
                        $0.frame.intersects(rect)
                }
                .compactMap(\.indexPath) ?? []
        )
        selectionIndexPaths = NativePhotoGridMarqueeSelectionPolicy.selection(
            initial: marqueeSelectionAtStart,
            hits: hitIndexPaths,
            extendsSelection: marqueeExtendsSelection
        )
        onSelectionCommitted?(selectionIndexPaths.max { $0.item < $1.item })
    }

    private func endMarquee() {
        marqueeOverlayView.isHidden = true
        marqueeOverlayView.frame = .zero
        marqueeStartPoint = nil
        marqueeSelectionAtStart = []
        marqueeExtendsSelection = false
        marqueeRect = nil
    }

    func consumePendingPointerSelection(in indexPaths: Set<IndexPath>) -> Bool {
        guard let pendingPointerSelectionIndexPath,
              indexPaths.contains(pendingPointerSelectionIndexPath) else {
            return false
        }
        self.pendingPointerSelectionIndexPath = nil
        return true
    }

    override func keyDown(with event: NSEvent) {
        let navigationKeyCodes: Set<UInt16> = [115, 116, 119, 121, 123, 124, 125, 126]
        let isNavigation = navigationKeyCodes.contains(event.keyCode)
        super.keyDown(with: event)
        guard isNavigation else { return }
        // AppKit may publish its native selection delegate callbacks after
        // `keyDown` returns. Resolve the final selected item on the next main
        // actor turn so the focus marker is not overwritten by that update.
        Task { @MainActor [weak self] in
            guard let self else { return }
            let focusedIndexPath = NativePhotoGridKeyboardFocusPolicy.focusedIndexPath(
                after: event.keyCode,
                selectedIndexPaths: selectionIndexPaths
            )
            onKeyboardFocusChanged?(focusedIndexPath)
            onSelectionCommitted?(focusedIndexPath)
        }
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            onKeyboardFocusChanged?(nil)
        }
        return resigned
    }
}

nonisolated enum NativePhotoGridMarqueeSelectionPolicy {
    static func selection<Element: Hashable>(
        initial: Set<Element>,
        hits: Set<Element>,
        extendsSelection: Bool
    ) -> Set<Element> {
        extendsSelection ? initial.union(hits) : hits
    }
}

nonisolated enum NativePhotoGridKeyboardFocusPolicy {
    static func focusedIndexPath(
        after keyCode: UInt16,
        selectedIndexPaths: Set<IndexPath>
    ) -> IndexPath? {
        guard !selectedIndexPaths.isEmpty else { return nil }
        switch keyCode {
        case 123, 126, 115, 116:
            return selectedIndexPaths.min { $0.item < $1.item }
        case 124, 125, 119, 121:
            return selectedIndexPaths.max { $0.item < $1.item }
        default:
            return selectedIndexPaths.first
        }
    }
}
