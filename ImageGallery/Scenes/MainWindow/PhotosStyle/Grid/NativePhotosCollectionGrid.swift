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
    /// Delete commands resolve inside the grid because it becomes first
    /// responder on click; see `NativePhotoCollectionView.onDeleteKey`.
    let onDeleteCommand: () -> Void
    /// Shared browsing anchor. It permits a grid restored after Viewer or a
    /// presentation switch to reveal the user's current photo without
    /// recreating the collection view or changing its selection.
    let scrollAnchorPhotoID: String?
    /// Reports the leading visible item while the user browses. The parent
    /// stores this per sidebar context, so returning to an album restores the
    /// place the user actually left rather than only the last selection.
    let onScrollAnchorChange: (UUID?) -> Void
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
        // Dragging is reserved for marquee selection. This collection is a
        // drop target for *incoming* file URLs (import) only — it is not a
        // drag source. Without a dragging source mask and pasteboard writer,
        // AppKit never starts a drag when the pointer leaves a thumbnail, so
        // the same gesture always box-selects instead of exporting a photo.
        // Export/reveal remains available from the context menu.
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
    final class Coordinator: NSObject, NSCollectionViewDelegate, NSCollectionViewPrefetching {
        private enum Section: Hashable {
            case library
        }

        private weak var collectionView: NSCollectionView?
        private weak var layout: NativePhotoGridFlowLayout?
        private var dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        private var photosByID: [UUID: Photo] = [:]
        private var orderedIDs: [UUID] = []
        /// This reverse index is only needed for unusually large programmatic
        /// selections. Keeping it lazy avoids allocating a third 50k-entry
        /// map before the user has performed an operation that needs one.
        private var indexByID: [UUID: Int]?
        private var mappedVisiblePhotosRevision: UInt?
        private var presentation = Presentation()
        private var selectedIDs: Set<UUID> = []
        private var selectionAnchorID: UUID?
        private var keyboardFocusedID: UUID?
        private var lastNativeFocusRequestID: UUID?
        private var scrollAnchorID: UUID?
        private var lastScrolledAnchorID: UUID?
        private var lastReportedScrollAnchorID: UUID?
        private var isSynchronizingSelection = false
        /// A marquee publishes a transient empty selection on press and a final
        /// one on release. SwiftUI can deliver the transient update *after* the
        /// release, so snapshot synchronization must stay paused for one turn.
        private var isMarqueeSettling = false
        private var onSelectionChange: ((SelectionState) -> Void)?
        private var onKeyboardFocusChange: ((UUID?) -> Void)?
        private var onScrollAnchorChange: ((UUID?) -> Void)?
        private var onDoubleTap: ((Photo) -> Void)?
        private var onDeleteCommand: (() -> Void)?
        private var onDrop: (([NSItemProvider]) -> Bool)?
        private var isDropTargeted: Binding<Bool>?
        private var prefetchTasks: [UUID: Task<Void, Never>] = [:]
        private var prefetchPixelSizes: [UUID: CGFloat] = [:]
        /// AppKit may request a very large prefetch batch on a fast fling.
        /// Keep speculative decode work bounded so memory and disk pressure do
        /// not grow with the size of the library.
        private let maximumPrefetchTasks = 24
        private weak var observedClipView: NSClipView?
        private var lastScrollOriginY: CGFloat?
        private var pageTransitionTask: Task<Void, Never>?
        private var pendingTransitionRevision: UInt?

        deinit {
            prefetchTasks.values.forEach { $0.cancel() }
            pageTransitionTask?.cancel()
            if let observedClipView {
                NotificationCenter.default.removeObserver(
                    self,
                    name: NSView.boundsDidChangeNotification,
                    object: observedClipView
                )
            }
        }

        fileprivate func install(on collectionView: NSCollectionView, layout: NativePhotoGridFlowLayout) {
            guard self.collectionView !== collectionView else { return }
            self.collectionView = collectionView
            self.layout = layout
            collectionView.delegate = self
            collectionView.prefetchDataSource = self
            installDirectionalPrefetchObservation(for: collectionView)
            PerformanceSignposts.thumbnailPrefetchConfigured()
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
                collectionView.onQuickLook = { [weak self] in
                    self?.handleQuickLook()
                }
                collectionView.onKeyboardFocusChanged = { [weak self] indexPath in
                    self?.handleKeyboardFocusChange(at: indexPath)
                }
                collectionView.onSelectionCommitted = { [weak self] indexPath in
                    self?.publishNativeSelection(preferredIndexPath: indexPath)
                }
                collectionView.onNavigateKey = { [weak self] keyCode in
                    self?.navigateWithArrowKey(keyCode) ?? false
                }
                collectionView.onDeleteKey = { [weak self] in
                    self?.handleDeleteKey() ?? false
                }
                collectionView.onMarqueeStateChanged = { [weak self] isActive in
                    self?.handleMarqueeStateChange(isActive: isActive)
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
            onScrollAnchorChange = view.onScrollAnchorChange
            onDoubleTap = view.onDoubleTap
            onDeleteCommand = view.onDeleteCommand
            onDrop = view.onDrop
            isDropTargeted = view.$isDropTargeted
            selectedIDs = view.selection.selectedIDs
            selectionAnchorID = view.selection.lastSelectedID ?? view.selection.selectedPhotoID
            let keyboardFocusChanged = keyboardFocusedID != view.keyboardFocusedPhotoID
            keyboardFocusedID = view.keyboardFocusedPhotoID
            scrollAnchorID = view.scrollAnchorPhotoID.flatMap(UUID.init(uuidString:))

            let photosChanged = mappedVisiblePhotosRevision != view.visiblePhotosRevision
            if photosChanged {
                // A metadata/relation revision may recompute visibility yet
                // leave the ordered result untouched. At 50k, avoid building
                // three identity maps merely to rediscover that the AppKit
                // collection already owns this exact page.
                let incomingIDs = view.photos.map(\.id)
                if incomingIDs == orderedIDs {
                    mappedVisiblePhotosRevision = view.visiblePhotosRevision
                } else {
                    let mapSignpost = PerformanceSignposts.beginGridDataMapBuild()
                    let dataMap = NativePhotoGridDataMap(photos: view.photos)
                    PerformanceSignposts.endGridDataMapBuild(mapSignpost)

                    // A sidebar switch used to apply the new snapshot first. The
                    // collection then reused visible cells, briefly showing their
                    // empty placeholder while prefetch began too late. Keep the
                    // current page on screen while the next page's first row joins
                    // the shared thumbnail pipeline; then swap one ready snapshot.
                    if shouldStagePageTransition(to: dataMap.orderedIDs, dataSource: dataSource) {
                        stagePageTransition(
                            dataMap: dataMap,
                            revision: view.visiblePhotosRevision,
                            presentation: Presentation(
                            thumbnailSize: CGFloat(view.thumbnailSize),
                            spacing: CGFloat(view.spacing),
                            cornerRadius: CGFloat(view.cornerRadius),
                            showFilename: view.showFilename,
                            showRatingBadge: view.showRatingBadge,
                            thumbnailCacheQuality: view.thumbnailCacheQuality,
                            thumbnailRefreshTokens: view.thumbnailRefreshTokens,
                            thumbnailRefreshRevision: view.thumbnailRefreshRevision,
                            unavailablePhotoIDs: view.unavailablePhotoIDs,
                            contextMenuActions: view.contextMenuActions,
                            onOpen: view.onDoubleTap,
                            onRelink: view.onRelink
                            )
                        )
                        return
                    }

                    cancelAllPrefetches()
                    pageTransitionTask?.cancel()
                    pendingTransitionRevision = nil
                    install(dataMap: dataMap, revision: view.visiblePhotosRevision)
                }
            }
            let previousCacheQuality = presentation.thumbnailCacheQuality
            let previousVisibleItemPresentation = presentation.visibleItemPresentation
            presentation = Presentation(
                thumbnailSize: CGFloat(view.thumbnailSize),
                spacing: CGFloat(view.spacing),
                cornerRadius: CGFloat(view.cornerRadius),
                showFilename: view.showFilename,
                showRatingBadge: view.showRatingBadge,
                thumbnailCacheQuality: view.thumbnailCacheQuality,
                thumbnailRefreshTokens: view.thumbnailRefreshTokens,
                thumbnailRefreshRevision: view.thumbnailRefreshRevision,
                unavailablePhotoIDs: view.unavailablePhotoIDs,
                contextMenuActions: view.contextMenuActions,
                onOpen: view.onDoubleTap,
                onRelink: view.onRelink
            )
            let visibleItemPresentationChanged = previousVisibleItemPresentation != presentation.visibleItemPresentation
            if previousCacheQuality != presentation.thumbnailCacheQuality {
                cancelAllPrefetches()
            }
            configureLayout()
            layout?.updateItemCount(orderedIDs.count)

            guard let dataSource else { return }
            if photosChanged, dataSource.snapshot().itemIdentifiers != orderedIDs {
                applySnapshot(to: dataSource)
            } else if photosChanged || visibleItemPresentationChanged || keyboardFocusChanged {
                refreshVisibleItems()
            }
            synchronizeSelection()
            restoreNativeKeyboardFocusIfNeeded()
        }

        private func shouldStagePageTransition(
            to incomingIDs: [UUID],
            dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        ) -> Bool {
            NativePhotoGridPageTransitionPolicy.shouldStage(
                incomingIDs: incomingIDs,
                currentIDs: dataSource?.snapshot().itemIdentifiers
            )
        }

        private func stagePageTransition(
            dataMap: NativePhotoGridDataMap,
            revision: UInt,
            presentation: Presentation
        ) {
            guard pendingTransitionRevision != revision else { return }
            pageTransitionTask?.cancel()
            pendingTransitionRevision = revision

            let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(
                quality: presentation.thumbnailCacheQuality
            )
            // A first viewport covers the common initial page without turning a
            // navigation action into a long all-page decode.
            let firstViewportURLs = dataMap.orderedIDs.prefix(
                NativePhotoGridPageTransitionPolicy.firstViewportPhotoLimit
            ).compactMap {
                dataMap.photosByID[$0]?.fileURL
            }
            pageTransitionTask = Task(priority: .userInitiated) { [weak self] in
                await withTaskGroup(of: Void.self) { group in
                    group.addTask {
                        await ImageLoader.prefetchThumbnails(
                            urls: firstViewportURLs,
                            maxPixelSize: maxPixelSize,
                            priority: .visible,
                            maximumConcurrentRequests: 4
                        )
                    }
                    group.addTask {
                        try? await Task.sleep(
                            nanoseconds: NativePhotoGridPageTransitionPolicy.maximumWarmupNanoseconds
                        )
                    }
                    await group.next()
                    group.cancelAll()
                }
                guard !Task.isCancelled else { return }
                self?.finishPageTransition(
                    dataMap: dataMap,
                    revision: revision,
                    presentation: presentation
                )
            }
        }

        private func finishPageTransition(
            dataMap: NativePhotoGridDataMap,
            revision: UInt,
            presentation: Presentation
        ) {
            guard pendingTransitionRevision == revision else { return }
            pendingTransitionRevision = nil
            pageTransitionTask = nil
            cancelAllPrefetches()
            install(dataMap: dataMap, revision: revision)
            self.presentation = presentation
            configureLayout()
            layout?.updateItemCount(orderedIDs.count)

            guard let dataSource else { return }
            applySnapshot(to: dataSource)
            synchronizeSelection()
            restoreNativeKeyboardFocusIfNeeded()
        }

        /// Separates the value-snapshot construction cost from AppKit's
        /// diffable data-source commit. At large library sizes the two have
        /// different remedies, so they must remain independently observable.
        private func applySnapshot(
            to dataSource: NSCollectionViewDiffableDataSource<Section, UUID>
        ) {
            let buildSignpost = PerformanceSignposts.beginGridSnapshotBuild()
            var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
            snapshot.appendSections([.library])
            snapshot.appendItems(orderedIDs, toSection: .library)
            PerformanceSignposts.endGridSnapshotBuild(buildSignpost)

            let isInitialSnapshot = dataSource.snapshot().numberOfItems == 0
            let applySignpost = isInitialSnapshot
                ? PerformanceSignposts.beginGridInitialSnapshotApply()
                : PerformanceSignposts.beginGridSnapshotApply()
            dataSource.apply(snapshot, animatingDifferences: false)
            if isInitialSnapshot {
                PerformanceSignposts.endGridInitialSnapshotApply(applySignpost)
            } else {
                PerformanceSignposts.endGridSnapshotApply(applySignpost)
            }
        }

        private func install(dataMap: NativePhotoGridDataMap, revision: UInt) {
            orderedIDs = dataMap.orderedIDs
            photosByID = dataMap.photosByID
            indexByID = nil
            mappedVisiblePhotosRevision = revision
        }

        private func index(for identifier: UUID) -> Int? {
            if let indexByID {
                return indexByID[identifier]
            }
            return orderedIDs.firstIndex(of: identifier)
        }

        private func indices(for identifiers: Set<UUID>) -> [Int] {
            guard !identifiers.isEmpty else { return [] }
            // Single and small selections are common and are cheaper to look
            // up directly than to retain a 50k-entry reverse index. A large
            // programmatic selection uses the index once rather than doing
            // quadratic linear searches.
            if identifiers.count <= 8 {
                return identifiers.compactMap { orderedIDs.firstIndex(of: $0) }
            }
            if indexByID == nil {
                indexByID = Dictionary(uniqueKeysWithValues: orderedIDs.enumerated().map { ($0.element, $0.offset) })
            }
            guard let indexByID else { return [] }
            return identifiers.compactMap { indexByID[$0] }
        }

        private func restoreNativeKeyboardFocusIfNeeded() {
            guard let keyboardFocusedID else {
                lastNativeFocusRequestID = nil
                return
            }
            guard lastNativeFocusRequestID != keyboardFocusedID,
                  let collectionView,
                  let window = collectionView.window,
                  window.isKeyWindow,
                  window.attachedSheet == nil,
                  NSApp.modalWindow == nil,
                  !MainWindowKeyboardFocusPolicy.isTextInputResponder(window.firstResponder) else { return }
            lastNativeFocusRequestID = keyboardFocusedID
            guard window.firstResponder !== collectionView else { return }
            window.makeFirstResponder(collectionView)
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

        func collectionView(
            _ collectionView: NSCollectionView,
            prefetchItemsAt indexPaths: [IndexPath]
        ) {
            prefetch(indexPaths: indexPaths)
        }

        private func prefetch(indexPaths: [IndexPath]) {
            let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(
                quality: presentation.thumbnailCacheQuality
            )
            for indexPath in indexPaths {
                guard prefetchTasks.count < maximumPrefetchTasks else { break }
                guard orderedIDs.indices.contains(indexPath.item),
                      let photo = photosByID[orderedIDs[indexPath.item]],
                      prefetchTasks[photo.id] == nil,
                      ThumbnailCache.shared.get(
                        url: photo.fileURL,
                        maxPixelSize: maxPixelSize
                      ) == nil else { continue }
                let photoID = photo.id
                let url = photo.fileURL
                prefetchPixelSizes[photoID] = maxPixelSize
                prefetchTasks[photoID] = Task(priority: .utility) { [weak self] in
                    _ = await ImageLoader.loadImageAsync(
                        at: url,
                        maxPixelSize: maxPixelSize,
                        priority: .prefetch
                    )
                    guard !Task.isCancelled else { return }
                    self?.prefetchTasks[photoID] = nil
                    self?.prefetchPixelSizes[photoID] = nil
                }
            }
        }

        private func installDirectionalPrefetchObservation(for collectionView: NSCollectionView) {
            guard let clipView = collectionView.enclosingScrollView?.contentView,
                  observedClipView !== clipView else { return }
            if let observedClipView {
                NotificationCenter.default.removeObserver(
                    self,
                    name: NSView.boundsDidChangeNotification,
                    object: observedClipView
                )
            }
            observedClipView = clipView
            lastScrollOriginY = clipView.bounds.origin.y
            clipView.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(visibleBoundsDidChange(_:)),
                name: NSView.boundsDidChangeNotification,
                object: clipView
            )
        }

        @objc private func visibleBoundsDidChange(_ notification: Notification) {
            guard let clipView = notification.object as? NSClipView,
                  let collectionView,
                  orderedIDs.count > 1 else { return }
            let originY = clipView.bounds.origin.y
            defer { lastScrollOriginY = originY }
            guard let previousY = lastScrollOriginY,
                  abs(originY - previousY) > 2 else { return }

            let visibleIndices = collectionView.visibleItems().compactMap { item -> Int? in
                collectionView.indexPath(for: item)?.item
            }
            guard let first = visibleIndices.min(), let last = visibleIndices.max() else { return }

            reportScrollAnchor(at: first)

            let lookAhead = 16
            let indices: [Int]
            if originY > previousY {
                indices = Array((last + 1)..<min(orderedIDs.count, last + 1 + lookAhead))
            } else {
                indices = Array(max(0, first - lookAhead)..<first)
            }
            prefetch(indexPaths: indices.map { IndexPath(item: $0, section: 0) })
        }

        private func reportScrollAnchor(at index: Int) {
            guard orderedIDs.indices.contains(index) else { return }
            let id = orderedIDs[index]
            guard lastReportedScrollAnchorID != id else { return }
            lastReportedScrollAnchorID = id
            onScrollAnchorChange?(id)
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            cancelPrefetchingForItemsAt indexPaths: [IndexPath]
        ) {
            for indexPath in indexPaths {
                guard orderedIDs.indices.contains(indexPath.item),
                      let photo = photosByID[orderedIDs[indexPath.item]],
                      let maxPixelSize = prefetchPixelSizes[photo.id] else { continue }
                prefetchTasks.removeValue(forKey: photo.id)?.cancel()
                prefetchPixelSizes[photo.id] = nil
                ImageLoader.cancelThumbnailPrefetch(
                    at: photo.fileURL,
                    maxPixelSize: maxPixelSize
                )
            }
        }

        private func cancelAllPrefetches() {
            let requests = prefetchPixelSizes.compactMap { photoID, maxPixelSize in
                photosByID[photoID].map { ($0.fileURL, maxPixelSize) }
            }
            prefetchTasks.values.forEach { $0.cancel() }
            prefetchTasks.removeAll(keepingCapacity: true)
            prefetchPixelSizes.removeAll(keepingCapacity: true)
            for (url, maxPixelSize) in requests {
                ImageLoader.cancelThumbnailPrefetch(at: url, maxPixelSize: maxPixelSize)
            }
        }

        private func handleMarqueeStateChange(isActive: Bool) {
            if isActive {
                isMarqueeSettling = true
                return
            }
            // The final selection is published before `endMarquee`. Let any
            // in-flight SwiftUI update from the transient empty selection pass
            // by, then resume normal synchronization on the next turn.
            DispatchQueue.main.async { [weak self] in
                self?.isMarqueeSettling = false
            }
        }

        private func synchronizeSelection() {
            guard let collectionView else { return }
            // While the pointer is down the marquee owns the selection. This
            // snapshot still describes the pre-drag state, so applying it now
            // would clear the rectangle the user is drawing.
            if (collectionView as? NativePhotoCollectionView)?.isTrackingMarquee == true
                || isMarqueeSettling {
                return
            }
            let indexPaths = Set(indices(for: selectedIDs).map { IndexPath(item: $0, section: 0) })
            if collectionView.selectionIndexPaths != indexPaths {
                isSynchronizingSelection = true
                collectionView.selectionIndexPaths = indexPaths
                isSynchronizingSelection = false
                if indexPaths.count == 1 {
                    collectionView.scrollToItems(at: indexPaths, scrollPosition: .nearestVerticalEdge)
                    lastScrolledAnchorID = selectedIDs.first
                }
            }
            synchronizeScrollAnchor()
        }

        private func synchronizeScrollAnchor() {
            guard let collectionView,
                  let scrollAnchorID,
                  lastScrolledAnchorID != scrollAnchorID,
                  let index = index(for: scrollAnchorID) else {
                return
            }
            collectionView.scrollToItems(
                at: [IndexPath(item: index, section: 0)],
                scrollPosition: .nearestVerticalEdge
            )
            lastScrolledAnchorID = scrollAnchorID
        }

        private func handleDoubleClick(at indexPath: IndexPath) {
            guard orderedIDs.indices.contains(indexPath.item),
                  let photo = photosByID[orderedIDs[indexPath.item]] else {
                return
            }
            onDoubleTap?(photo)
        }

        /// Space raises Quick Look over the current selection. All selected
        /// photos are previewed in their on-screen order so the panel's
        /// left/right stepping follows the same sequence the user sees. The
        /// shared resolver keeps this rule identical to the window-level
        /// Space fallback, so focus location never changes what gets previewed.
        private func handleQuickLook() {
            guard let collectionView else { return }
            // Convert AppKit's live selection index paths into stable IDs,
            // preserving display order for the fallback anchor.
            let orderedSelected = collectionView.selectionIndexPaths
                .sorted { $0.item < $1.item }
                .compactMap { path -> UUID? in
                    orderedIDs.indices.contains(path.item) ? orderedIDs[path.item] : nil
                }
            let anchorID = selectionAnchorID ?? keyboardFocusedID ?? orderedSelected.first
            let preview = QuickLookSelectionResolver.resolve(
                orderedIDs: orderedIDs,
                fileURLsByID: photosByID.mapValues(\.fileURL),
                selectedIDs: Set(orderedSelected),
                anchorID: anchorID
            )
            // Pass the resolved list straight to toggle: when the panel is
            // already visible, Space must close it even if the selection was
            // cleared while previewing (empty URLs → the policy still dismisses).
            QuickLookController.shared.toggle(
                fileURLs: preview.fileURLs,
                at: preview.startIndex
            )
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

        /// Consumes ⌫ only when there is something to delete. Returning false
        /// leaves the key on AppKit's normal responder path so an empty grid
        /// never swallows a system beep or a host shortcut.
        /// Forwards unconditionally. `GridViewModel.handleDelete()` already
        /// decides whether there is anything to delete using the SwiftUI-owned
        /// selection, which is the single source of truth; `selectedIDs` here is
        /// a cache filled on the previous `update(from:)`, so testing it first
        /// dropped key presses whenever the two were one pass out of step.
        private func handleDeleteKey() -> Bool {
            guard let onDeleteCommand else { return false }
            onDeleteCommand()
            return true
        }

        /// Applies Finder-style directional navigation. The AppKit collection
        /// view only steps linearly and cannot move a full row, so the pure
        /// policy resolves the destination and this method commits it to both
        /// the native selection and the SwiftUI-owned state. Returns whether a
        /// destination existed, so unsupported keys can fall back to AppKit.
        private func navigateWithArrowKey(_ keyCode: UInt16) -> Bool {
            guard let collectionView,
                  NativePhotoGridKeyboardNavigationPolicy.isDirectional(keyCode),
                  let columns = layout?.resolvedColumnCount else { return false }

            // A missing (or stale) anchor lets the policy enter at an edge
            // rather than swallowing the first key press.
            let anchorID = keyboardFocusedID ?? selectionAnchorID ?? selectedIDs.first
            let current = anchorID.flatMap { index(for: $0) }
            guard let target = NativePhotoGridKeyboardNavigationPolicy.targetIndex(
                from: current,
                keyCode: keyCode,
                columnCount: columns,
                itemCount: orderedIDs.count
            ) else { return false }

            let targetPath = IndexPath(item: target, section: 0)
            let targetID = orderedIDs[target]
            let targetPaths: Set<IndexPath> = [targetPath]

            // Keep native selection, focus marker, SwiftUI selection and the
            // scroll position in agreement without re-entering the delegate
            // callbacks that would otherwise republish each change separately.
            isSynchronizingSelection = true
            collectionView.selectionIndexPaths = targetPaths
            isSynchronizingSelection = false
            collectionView.scrollToItems(at: targetPaths, scrollPosition: .nearestVerticalEdge)
            lastScrolledAnchorID = targetID

            keyboardFocusedID = targetID
            onKeyboardFocusChange?(targetID)
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem else { continue }
                item.setKeyboardFocused(item.representedPhotoID == targetID)
            }
            onSelectionChange?(SelectionState(
                selectedIDs: [targetID],
                lastSelectedID: targetID,
                selectedPhotoID: targetID
            ))
            return true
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

        // No `pasteboardWriterForItemAt`: thumbnails are not a drag source.
        // Any drag in this view is handled by NativePhotoCollectionView's
        // marquee logic, so photos can never be dragged out of the library.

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
            var thumbnailRefreshRevision: UInt = 0
            var unavailablePhotoIDs: Set<UUID> = []
            var contextMenuActions = NativePhotoContextMenuActions.disabled
            var onOpen: (Photo) -> Void = { _ in }
            var onRelink: (Photo) -> Void = { _ in }

            /// Keep closures out of the refresh identity. They are recreated
            /// by SwiftUI body updates but do not change already visible cell
            /// pixels or their contextual menu data.
            var visibleItemPresentation: NativePhotoGridVisibleItemPresentation {
                NativePhotoGridVisibleItemPresentation(
                    cornerRadius: cornerRadius,
                    showFilename: showFilename,
                    showRatingBadge: showRatingBadge,
                    thumbnailCacheQuality: thumbnailCacheQuality,
                    thumbnailRefreshRevision: thumbnailRefreshRevision,
                    unavailablePhotoIDs: unavailablePhotoIDs,
                    contextMenuAlbums: contextMenuActions.albums
                )
            }
        }
    }
}

/// The part of grid presentation that can change a visible item's content.
/// Keeping this value-semantic prevents unrelated SwiftUI state (selection,
/// toolbar state and fresh action closures) from repeatedly rebuilding every
/// on-screen AppKit cell while the user scrolls.
struct NativePhotoGridVisibleItemPresentation: Equatable {
    let cornerRadius: CGFloat
    let showFilename: Bool
    let showRatingBadge: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshRevision: UInt
    let unavailablePhotoIDs: Set<UUID>
    let contextMenuAlbums: [NativePhotoContextMenuAlbum]
}

/// A single-pass identity map for the AppKit grid. At 50k items this avoids
/// three independent temporary arrays while retaining the exact snapshot order.
@MainActor
struct NativePhotoGridDataMap {
    let orderedIDs: [UUID]
    let photosByID: [UUID: Photo]

    init(photos: [Photo]) {
        var orderedIDs: [UUID] = []
        orderedIDs.reserveCapacity(photos.count)
        var photosByID: [UUID: Photo] = [:]
        photosByID.reserveCapacity(photos.count)
        for photo in photos {
            orderedIDs.append(photo.id)
            photosByID[photo.id] = photo
        }
        self.orderedIDs = orderedIDs
        self.photosByID = photosByID
    }
}
