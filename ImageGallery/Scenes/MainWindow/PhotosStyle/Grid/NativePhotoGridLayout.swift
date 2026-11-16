import AppKit

/// Keeps the visual grid density stable while a split-view sidebar animates.
/// A user-selected thumbnail size chooses the column count once. Subsequent
/// width changes resize the cells inside that count instead of allowing the
/// flow layout to drop or add a whole column at any threshold.
nonisolated enum NativePhotoGridMetrics {
    /// A preserved column count may be correct while the sidebar animates,
    /// but it must not turn a grid into one enormous cell after a user grows
    /// the window. This leaves a little visual breathing room before a
    /// re-balance and then returns to the selected density.
    static let maximumPreferredCellExpansion: CGFloat = 1.25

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
    /// Set when a toolbar zoom step owns the column count for the next pass.
    /// One preset step must move exactly one column, even when the retained
    /// cells sit just outside the new preset's expansion budget.
    private var userZoomOwnsColumnCount = false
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
                userZoomOwnsColumnCount = true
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
            x: rowOriginX(row: row, columns: columns)
                + CGFloat(column) * (itemSize.width + minimumInteritemSpacing),
            y: sectionInset.top
                + CGFloat(row) * (itemSize.height + minimumLineSpacing),
            width: itemSize.width,
            height: itemSize.height
        )
        return attributes
    }

    /// A lone, small result set should not look stranded at the leading edge
    /// of a wide library canvas. Keep normal grids and their final partial row
    /// leading-aligned for predictable scan order; only center a collection
    /// that cannot fill its first row.
    private func rowOriginX(row: Int, columns: Int) -> CGFloat {
        guard row == 0, preparedItemCount > 0, preparedItemCount < columns else {
            return sectionInset.left
        }
        let contentWidth = max(0, preparedViewportSize.width - sectionInset.left - sectionInset.right)
        let groupWidth = CGFloat(preparedItemCount) * itemSize.width
            + CGFloat(max(0, preparedItemCount - 1)) * minimumInteritemSpacing
        return sectionInset.left + max(0, floor((contentWidth - groupWidth) / 2))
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
        // AppKit may briefly report a near-zero clip-view width while a
        // NavigationSplitView rebuilds (for example, after an appearance
        // change). Resolving the persistent column policy at that instant
        // would lock a normal library into one oversized column. A supported
        // detail pane is at least 500 pt wide, so wait for one intended cell
        // plus the grid insets before establishing the initial column count.
        let initialResolutionWidth = preferredCellWidth + sectionInset.left + sectionInset.right
        guard policy.columnCount != nil || viewportWidth >= initialResolutionWidth else {
            return false
        }

        // Column stability is useful for small sidebar-width changes, but a
        // one-column layout chosen in a compact window must be allowed to
        // recover when that same window is enlarged. Otherwise the retained
        // count stretches a 240 pt thumbnail across most of the screen. Only
        // re-balance after a material expansion, keeping ordinary resize and
        // sidebar transitions visually calm.
        if let columnCount = policy.columnCount {
            let zoomOwnsCount = userZoomOwnsColumnCount
            userZoomOwnsColumnCount = false
            let fittedWidth = fittedCellWidth(
                for: columnCount,
                viewportWidth: viewportWidth,
                spacing: minimumInteritemSpacing
            )
            // Preserve the column count through ordinary sidebar movement,
            // but do not preserve it past either visual extreme. The upper
            // bound avoids a single oversized photo after enlargement; the
            // lower bound uses the resize-safe width calculated for the
            // supported sidebar range, so shrinking a previously very wide
            // window cannot leave a row of thumbnail-sized slivers.
            //
            // A zoom step owns the count for this pass: pressing one preset
            // step should move one column, not jump to whatever the new
            // preset resolves to naturally. Slivers still lose, because the
            // lower bound remains in force.
            if fittedWidth < minimumCellWidth
                || (!zoomOwnsCount && fittedWidth > preferredCellWidth * NativePhotoGridMetrics.maximumPreferredCellExpansion) {
                policy.reset()
                layoutState?.columnCount = nil
            }
        }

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

    private func fittedCellWidth(
        for columnCount: Int,
        viewportWidth: CGFloat,
        spacing: CGFloat
    ) -> CGFloat {
        let usableWidth = viewportWidth - sectionInset.left - sectionInset.right
        guard columnCount > 0, usableWidth > 0 else { return 0 }
        return (usableWidth - CGFloat(columnCount - 1) * spacing) / CGFloat(columnCount)
    }
}

private extension NSEdgeInsets {
    func matches(_ other: NSEdgeInsets) -> Bool {
        top == other.top && left == other.left && bottom == other.bottom && right == other.right
    }
}

@MainActor
final class NativePhotoGridScrollView: NSScrollView {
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
