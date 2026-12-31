import AppKit

@MainActor
final class NativePhotoGridLayoutState {
    // Reuse a viewport only for the very next mount in this window.
    var previousViewport: (id: UUID, bounds: CGRect)?
    var columnCount: Int?
    var preferredCellWidth: CGFloat?
    private(set) var sidebarTransitionActive = false
    // AppKit can resize the split view before SwiftUI reports its visibility.
    // Preserve columns for an unchanged host window even on those early frames.
    var columnWindowWidth: CGFloat?
    var resolvedViewportWidth: CGFloat?
    var sidebarViewportWidth: CGFloat?
    private var sidebarSettleTask: Task<Void, Never>?

    private(set) var viewerPresented = false

    func setViewerPresented(_ presented: Bool) {
        guard viewerPresented != presented else { return }
        viewerPresented = presented
        // Restore the library sidebar before applying the emergency size limits.
        // A real window resize while viewing is handled by the settle pass.
        if !presented { beginSidebarTransition(preserveScroll: false) }
    }

    func beginSidebarTransition(preserveScroll: Bool = true) {
        if preserveScroll && !viewerPresented {
            (gridView?.enclosingScrollView as? NativePhotoGridScrollView)?.capturePanelAnchor()
        }
        sidebarTransitionActive = true
        noteSidebarLayoutChange()
    }

    func noteSidebarLayoutChange() {
        guard sidebarTransitionActive else { return }
        sidebarSettleTask?.cancel()
        sidebarSettleTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.sidebarTransitionActive = false
            (self?.gridView?.enclosingScrollView as? NativePhotoGridScrollView)?.finishPanelTransition()
            // The last resize can arrive while the column lock is still
            // active. Re-evaluate once after it settles, so a very narrow
            // inspector canvas does not retain unusably small cells until the
            // next unrelated window resize.
            guard let grid = self?.gridView,
                  let layout = grid.collectionViewLayout as? NativePhotoGridFlowLayout else { return }
            let width = grid.enclosingScrollView?.contentSize.width ?? grid.bounds.width
            if layout.updateItemSize(forViewportWidth: width) {
                layout.invalidateLayout()
            }
        }
    }
    /// 网格本体。查看器打开时要向它索取缩略图的屏幕矩形，作为转场起点。
    /// weak：layoutState 的生命周期属于 SwiftUI，网格由 AppKit 持有。
    weak var gridView: NativePhotoCollectionView?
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
    private(set) var sectionInset = NativePhotoGridMetrics.sectionInset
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
            (collectionView?.enclosingScrollView as? NativePhotoGridScrollView)?.clearPanelAnchor()
            // A thumbnail zoom step (toolbar ⌘± or a preset change) owns the
            // thumbnail size; the column count is derived from the new
            // preset's natural fit. This matches the direct-manipulation
            // contract of native photo apps: zooming to a density always
            // yields that density, never a preserved neighbor count.
            policy.reset()
            layoutState?.sidebarViewportWidth = nil
            layoutState?.columnCount = nil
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

    func visibleRange(in rect: NSRect) -> ClosedRange<Int>? {
        guard preparedItemCount > 0, rect.height > 0 else { return nil }
        let columns = max(1, effectiveColumnCount ?? policy.columnCount ?? 1)
        let rowStride = itemSize.height + minimumLineSpacing
        guard rowStride > 0 else { return nil }

        let firstRow = max(
            0,
            Int(floor((rect.minY - sectionInset.top + minimumLineSpacing) / rowStride))
        )
        let lastRow = max(
            firstRow,
            Int(ceil((rect.maxY - sectionInset.top) / rowStride)) - 1
        )
        let firstItem = min(preparedItemCount, firstRow * columns)
        let lastItem = min(preparedItemCount, (lastRow + 1) * columns)

        guard firstItem < lastItem else { return nil }
        return firstItem...(lastItem - 1)
    }

    override func layoutAttributesForElements(in rect: NSRect) -> [NSCollectionViewLayoutAttributes] {
        let work = PerformanceMetricsRecorder.shared.beginGridWork()
        defer { PerformanceMetricsRecorder.shared.endInterval(work, name: "GridLayoutQuery") }
        guard let range = visibleRange(in: rect) else { return [] }
        return range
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
        layoutState?.noteSidebarLayoutChange()
        // AppKit may briefly report a near-zero clip-view width while a
        // NavigationSplitView rebuilds (for example, after an appearance
        // change). Resolving the persistent column policy at that instant
        // would lock a normal library into one oversized column. A supported
        // Wait for either one intended cell plus insets, or the supported
        // compact inspector canvas. The latter can be narrower than a chosen
        // thumbnail preset and still needs a valid one-column layout.
        let initialResolutionWidth = min(
            preferredCellWidth + sectionInset.left + sectionInset.right,
            LayoutMetrics.mainContentMinWidthWithInspector
        )
        guard policy.columnCount != nil || viewportWidth >= initialResolutionWidth else {
            return false
        }

        // Column stability is useful for small sidebar-width changes, but a
        // one-column layout chosen in a compact window must be allowed to
        // recover when that same window is enlarged. Otherwise the retained
        // count stretches a 240 pt thumbnail across most of the screen. Only
        // re-balance after a material expansion, keeping ordinary resize and
        // sidebar transitions visually calm.
        let windowWidth = layoutState?.gridView?.window?.frame.width
        let sameWindowWidth = windowWidth != nil && layoutState?.columnWindowWidth == windowWidth
        layoutState?.columnWindowWidth = windowWidth
        // The mounted grid supplies transition endpoints, but the viewer’s
        // transient inspector width must not choose a new library density.
        if layoutState?.sidebarTransitionActive == true {
            layoutState?.sidebarViewportWidth = viewportWidth
        } else if layoutState?.viewerPresented != true, let columnCount = policy.columnCount {
            if layoutState?.sidebarViewportWidth != viewportWidth {
                layoutState?.sidebarViewportWidth = nil
            }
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
            // At relaunch AppKit can report the final window frame before
            // the clip view leaves its restored narrow width. A change larger
            // than the entire sidebar cannot be a sidebar toggle alone.
            let growth = viewportWidth - (layoutState?.resolvedViewportWidth ?? viewportWidth)
            let canRebalance = growth > PhotosSidebarWidthPolicy.maximum
                || (!sameWindowWidth && layoutState?.sidebarViewportWidth == nil)
            if fittedWidth < minimumCellWidth
                || (canRebalance && fittedWidth > preferredCellWidth * NativePhotoGridMetrics.maximumPreferredCellExpansion) {
                policy.reset()
                layoutState?.columnCount = nil
            }
        }

        let choosingColumns = policy.columnCount == nil
        guard let resolved = policy.resolve(
            availableWidth: viewportWidth,
            preferredCellWidth: preferredCellWidth,
            minimumCellWidth: minimumCellWidth,
            spacing: minimumInteritemSpacing,
            horizontalInsets: sectionInset.left + sectionInset.right
        ) else { return false }
        if choosingColumns { layoutState?.resolvedViewportWidth = viewportWidth }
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
