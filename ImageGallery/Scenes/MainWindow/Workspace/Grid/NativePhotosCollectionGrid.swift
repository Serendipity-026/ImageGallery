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
    let showKindBadges: Bool
    let showImageKindBadges: Bool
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
        // 转场起点要从网格里现取（cell 的屏幕矩形与当前位图），
        // 所以共享状态持有它；weak 避免 AppKit 视图被 SwiftUI 状态拖住。
        layoutState.gridView = collectionView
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

        // NSCollectionView installs its own opaque control-background fill as soon
        // as it becomes a scroll view's document view, and AppKit re-enables the
        // enclosing scroll view's background at the same time. Both would cover the
        // page's content canvas matte, so the grid must stay transparent and let the
        // SwiftUI page background show through. The background settings are applied
        // after `documentView` for that reason.
        collectionView.backgroundColors = [NSColor.clear]

        let scrollView = NativePhotoGridScrollView()
        scrollView.setAccessibilityIdentifier("nativePhotoGrid")
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = NSScroller.preferredScrollerStyle == .overlay
        scrollView.scrollerStyle = NSScroller.preferredScrollerStyle
        scrollView.documentView = collectionView
        scrollView.drawsBackground = false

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
        enum Section: Hashable {
            case library
        }

        weak var collectionView: NSCollectionView?
        weak var layout: NativePhotoGridFlowLayout?
        var dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        var photosByID: [UUID: Photo] = [:]
        var orderedIDs: [UUID] = []
        /// This reverse index is only needed for unusually large programmatic
        /// selections. Keeping it lazy avoids allocating a third 50k-entry
        /// map before the user has performed an operation that needs one.
        var indexByID: [UUID: Int]?
        var mappedVisiblePhotosRevision: UInt?
        var presentation = NativePhotoGridPresentation()
        var selectedIDs: Set<UUID> = []
        var selectionAnchorID: UUID?
        var keyboardFocusedID: UUID?
        var lastNativeFocusRequestID: UUID?
        var scrollAnchorID: UUID?
        var lastScrolledAnchorID: UUID?
        var lastReportedScrollAnchorID: UUID?
        var isSynchronizingSelection = false
        /// A marquee publishes a transient empty selection on press and a final
        /// one on release. SwiftUI can deliver the transient update *after* the
        /// release, so snapshot synchronization must stay paused for one turn.
        var isMarqueeSettling = false
        var onSelectionChange: ((SelectionState) -> Void)?
        var onKeyboardFocusChange: ((UUID?) -> Void)?
        var onScrollAnchorChange: ((UUID?) -> Void)?
        var onDoubleTap: ((Photo) -> Void)?
        var onDeleteCommand: (() -> Void)?
        var onDrop: (([NSItemProvider]) -> Bool)?
        var isDropTargeted: Binding<Bool>?
        var prefetchTasks: [UUID: Task<Void, Never>] = [:]
        var prefetchPixelSizes: [UUID: CGFloat] = [:]
        /// AppKit may request a very large prefetch batch on a fast fling.
        /// Keep speculative decode work bounded so memory and disk pressure do
        /// not grow with the size of the library.
        let maximumPrefetchTasks = 24
        weak var observedClipView: NSClipView?
        var lastScrollOriginY: CGFloat?
        var pageTransitionTask: Task<Void, Never>?
        var viewerWarmupTask: Task<Void, Never>?
        var pendingTransitionRevision: UInt?

        deinit {
            prefetchTasks.values.forEach { $0.cancel() }
            pageTransitionTask?.cancel()
            viewerWarmupTask?.cancel()
            if let observedClipView {
                NotificationCenter.default.removeObserver(
                    self,
                    name: NSView.boundsDidChangeNotification,
                    object: observedClipView
                )
            }
        }

        func install(on collectionView: NSCollectionView, layout: NativePhotoGridFlowLayout) {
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
            let scopeChanged = presentation.contextMenuActions.batchScope != view.contextMenuActions.batchScope
                || (view.contextMenuActions.batchScope != nil && selectedIDs != view.selection.selectedIDs)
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
                            presentation: NativePhotoGridPresentation(
                            thumbnailSize: CGFloat(view.thumbnailSize),
                            spacing: CGFloat(view.spacing),
                            cornerRadius: CGFloat(view.cornerRadius),
                            showFilename: view.showFilename,
                            showKindBadges: view.showKindBadges,
                            showImageKindBadges: view.showImageKindBadges,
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
            presentation = NativePhotoGridPresentation(
                thumbnailSize: CGFloat(view.thumbnailSize),
                spacing: CGFloat(view.spacing),
                cornerRadius: CGFloat(view.cornerRadius),
                showFilename: view.showFilename,
                showKindBadges: view.showKindBadges,
                showImageKindBadges: view.showImageKindBadges,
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
            } else if photosChanged || visibleItemPresentationChanged || keyboardFocusChanged || scopeChanged {
                refreshVisibleItems()
            }
            synchronizeSelection()
            restoreNativeKeyboardFocusIfNeeded()
        }
        func restoreNativeKeyboardFocusIfNeeded() {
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
        func configureLayout() {
            guard let layout else { return }
            let cellSize = ThumbnailSizingPolicy.clamp(presentation.thumbnailSize)
            let spacing = max(2, min(18, presentation.spacing))
            let labelHeight: CGFloat = 27 + (presentation.showFilename ? 20 : 0)
            let sectionInset = NativePhotoGridMetrics.sectionInset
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
        func refreshVisibleItems() {
            guard let collectionView else { return }
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem,
                      let photoID = item.representedPhotoID,
                      let photo = photosByID[photoID] else { continue }
                item.apply(photo: photo, configuration: itemConfiguration(for: photo))
                item.setKeyboardFocused(photoID == keyboardFocusedID)
            }
            scheduleViewerWarmup()
        }
        func scheduleViewerWarmup() {
            viewerWarmupTask?.cancel()
            viewerWarmupTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 400_000_000)
                guard !Task.isCancelled, let self, let collectionView = self.collectionView else { return }
                let urls = collectionView.visibleItems().compactMap { item -> URL? in
                    guard let item = item as? NativePhotoCollectionItem,
                          let id = item.representedPhotoID else { return nil }
                    return self.photosByID[id]?.fileURL
                }
                await ImageLoader.prefetchThumbnails(
                    urls: Array(urls.prefix(8)),
                    maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
                    priority: .warmup,
                    maximumConcurrentRequests: 1
                )
            }
        }
        @objc func accessibilityDisplayPreferencesDidChange() {
            refreshVisibleItems()
        }
        func itemConfiguration(for photo: Photo) -> NativePhotoCollectionItem.Configuration {
            NativePhotoCollectionItem.Configuration(
                cornerRadius: presentation.cornerRadius,
                showFilename: presentation.showFilename,
                showKindBadges: presentation.showKindBadges,
                showImageKindBadges: presentation.showImageKindBadges,
                thumbnailCacheQuality: presentation.thumbnailCacheQuality,
                thumbnailRefreshToken: presentation.thumbnailRefreshTokens[photo.id, default: 0],
                isUnavailable: presentation.unavailablePhotoIDs.contains(photo.id),
                contextMenuActions: presentation.contextMenuActions,
                onOpen: presentation.onOpen,
                onRelink: presentation.onRelink
            )
        }
    }
}
