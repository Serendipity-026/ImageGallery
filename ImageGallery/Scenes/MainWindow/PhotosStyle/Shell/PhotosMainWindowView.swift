import SwiftUI

struct PhotosMainWindowView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    @Binding var showSidebar: Bool
    @Binding var isDropTargeted: Bool
    @Binding var isSearchFocused: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void
    let onToastDismiss: () -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    @State private var showingFilter = false
    @State private var isViewerInspectorPresented = false
    @State private var isBatchInspectorPresented = false
    @State private var isBatchInspectorDrawerPresented: Bool?
    @State private var availableWorkspaceWidth: CGFloat = .zero
    @State private var isViewerSidebarPresented = false
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) private var isViewerFilmstripVisible = true
    /// Makes custom AppKit accessibility preferences observable to SwiftUI
    /// presentation modes as soon as macOS changes them.
    @State private var accessibilityDisplayPreferencesRevision = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The revision is intentionally read here so grid/list children
        // recompute their contrast and motion tokens after the AppDelegate
        // receives macOS's accessibility display preference notification.
        let _ = accessibilityDisplayPreferencesRevision

        toolbarRoutedContent
        // The result snapshot is intentionally delayed while the user types.
        // Keep selection stable for that same interval, then retain only the
        // photos that remain in the newly presented result.
        .onChange(of: model.grid.presentedSearchText) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: model.grid.selection.selectedIDs) { _, selectedIDs in
            if selectedIDs.count < 2 {
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
            }
        }
        .onChange(of: photoDetailCommands.openBatchInspector) { _, _ in
            guard model.grid.selectedPhotosInVisible.count > 1 else { return }
            isBatchInspectorPresented = true
        }
        .onChange(of: isBatchInspectorPresented) { _, _ in
            synchronizeBatchInspectorPresentation()
        }
        // Import results belong to the collection context in which the import
        // completed. Do not carry a bottom banner into another sidebar page,
        // especially an empty Recycle Bin where it competes with the state.
        .onChange(of: model.sidebarSelection) { oldSelection, newSelection in
            guard oldSelection != newSelection else { return }
            dismissImportSessionBanner()
        }
        .onChange(of: mode.contentMode) { _, contentMode in
            if contentMode != .library {
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
                dismissImportSessionBanner()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .imageGalleryAccessibilityDisplayPreferencesDidChange
            )
        ) { _ in
            accessibilityDisplayPreferencesRevision &+= 1
        }
        .overlay {
            feedbackOverlay
        }
        .overlay(alignment: .bottomTrailing) {
            if AppRuntimeEnvironment.isUITesting() {
                let state = "increaseContrast=\(increaseContrastOverride);reduceMotion=\(reduceMotionOverride)"
                Text(verbatim: state)
                    .font(.system(size: 1))
                    .frame(width: 1, height: 1)
                    .opacity(0.001)
                    .accessibilityLabel(Text(verbatim: state))
                    .accessibilityIdentifier("uiTestAccessibilityDisplayState")
            }
        }
    }

    private var mainSplitView: some View {
        PhotosMainSplitView(
            model: model,
            mode: mode,
            gridLayoutState: model.grid.nativeGridLayoutState,
            isDropTargeted: $isDropTargeted,
            showSidebar: $showSidebar,
            isViewerSidebarPresented: $isViewerSidebarPresented,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            photoDetailCommands: $photoDetailCommands,
            isViewerInspectorPresented: $isViewerInspectorPresented,
            onDrop: onDrop,
            onPhotoDoubleTap: onPhotoDoubleTap
        )
    }

    /// Keep the NavigationSplitView host stable while its toolbar contents
    /// follow the window mode. Replacing the modifier host rebuilt the entire
    /// split view during Viewer dismissal, producing a visible window flash
    /// and occasionally leaving a stale collection element after round trips.
    private var toolbarRoutedContent: some View {
        workspaceContent
            .toolbar {
                routedToolbar
            }
    }

    /// The inspector belongs to the same task surface as the selection it
    /// describes. Keeping it in-window avoids the detached utility panel and
    /// makes the grid remain available while a batch edit is in progress.
    private var workspaceContent: some View {
        HStack(spacing: 0) {
            mainSplitView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if shouldUseBatchInspectorDrawer {
                batchInspectorDrawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { updateAvailableWorkspaceWidth(proxy.size.width) }
                    .onChange(of: proxy.size.width) { _, width in
                        updateAvailableWorkspaceWidth(width)
                    }
            }
        }
        .background {
            PhotoInfoInspectorPanelHost(
                isPresented: shouldPresentFloatingBatchInspector,
                configuration: .batch,
                content: { batchInspectorContent(showsHeader: false) },
                onDismiss: { isBatchInspectorPresented = false }
            )
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: isBatchInspectorPresented
        )
    }

    /// Batch edits use the same edge-attached inspector treatment as Viewer
    /// details. Keeping it flush with the window's trailing edge lets the
    /// system material and divider establish hierarchy without introducing a
    /// second floating-card language beside the Library grid.
    private var batchInspectorDrawer: some View {
        batchInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(.regularMaterial)
            .overlay(alignment: .leading) {
                Divider()
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }

    @ToolbarContentBuilder
    private var routedToolbar: some ToolbarContent {
        switch mode.toolbarMode {
        case .library:
            if !usesContextWorkspaceToolbar {
                // Document actions lead the toolbar so importing is reachable
                // without opening a menu, matching how a photo library is
                // driven. Delete keeps its own item beside the pair: a
                // destructive action should not read as a third step of
                // import/export.
                PhotosToolbarGroupItem(id: "library.documentActions") {
                    PhotosToolbarDocumentActions(
                        hasSelection: !model.grid.selectedPhotosInVisible.isEmpty,
                        onImport: { model.importVM.startImport() },
                        onExport: { model.grid.batchExport() }
                    )
                }

                PhotosToolbarGroupItem(id: "library.delete") {
                    PhotosToolbarDeleteAction(
                        hasSelection: !model.grid.selectedPhotosInVisible.isEmpty,
                        onDelete: { model.grid.handleDelete() }
                    )
                }

                LibraryToolbar(
                    thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                    sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                    viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                    filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                    showingFilter: $showingFilter,
                    folders: folders,
                    tags: tags,
                    onCreateSmartFolder: {
                        model.grid.pendingSmartFolderFilter = model.filterState
                        model.grid.showingNewSmartFolderSheet = true
                        showingFilter = false
                    },
                    searchText: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                    isSearchFocused: $isSearchFocused,
                    onSearchSubmit: {
                        model.grid.setSearchTextImmediately(model.grid.searchText)
                        model.grid.recordRecentSearch(model.grid.searchText)
                    },
                    zoomIn: { model.grid.zoomIn() },
                    zoomOut: { model.grid.zoomOut() }
                )

                // Batch edits follow the live selection, as they do in the
                // right-click menu. The cluster stays mounted in every state
                // so the toolbar keeps the same buttons — and the same item
                // positions — before and after the first selection.
                let selectedCount = model.grid.selectedPhotosInVisible.count
                ToolbarItem(id: "library.selection", placement: .primaryAction) {
                    NativePhotosToolbarSelectionControls(
                        actions: .make(for: model) {
                            photoDetailCommands.openBatchInspector += 1
                        },
                        selectedCount: selectedCount,
                        isSelectionFavorited: model.grid.selectedPhotosInVisible.allSatisfy(\.isFavoriteComputed),
                        isInDuplicatesMode: model.sidebarSelection == .duplicates,
                        albums: PhotoSelectionContextPresentation.albums(
                            folders: model.grid.folders,
                            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                            selected: model.grid.selectedPhotosInVisible
                        ),
                        tags: PhotoSelectionContextPresentation.tags(
                            allTags: model.grid.allTags,
                            selected: model.grid.selectedPhotosInVisible
                        )
                    )
                }
            }
        case .viewer:
            let photo = model.grid.immersivePhoto
            ViewerToolbar(
                actions: .make(
                    commandTokens: $photoDetailCommands,
                    dismiss: { model.grid.exitImmersive() },
                    share: {
                        guard !model.grid.shouldThrottleShareRequest() else { return }
                        let urls = model.grid.shareSelectedURLs()
                        guard !urls.isEmpty else { return }
                        model.grid.sharingURLs = urls
                    },
                    rotateLeft: { model.grid.rotateSelected(clockwise: false) },
                    rotateRight: { model.grid.rotateSelected(clockwise: true) },
                    addToAlbum: addCurrentTriagePhoto(to:)
                ),
                context: ViewerToolbarContext(
                    isFavorite: photo?.isFavoriteComputed ?? false,
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented,
                    isFilmstripVisible: isViewerFilmstripVisible
                ),
                isEnabled: photo != nil,
                albums: folders,
                isTriageSession: model.sidebarSelection == .unfiled
            )
        case .recycleBinViewer:
            RecycleBinViewerToolbar(
                actions: RecycleBinViewerToolbarActions(
                    dismiss: { model.grid.exitImmersive() },
                    restore: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDelete: { model.grid.requestPermanentDeleteSelected() }
                ),
                isEnabled: model.grid.immersivePhoto?.isInTrash == true
            )
        case .recycleBin:
            RecycleBinToolbar(
                selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                trashedCount: model.grid.trashedCount,
                actions: RecycleBinToolbarActions(
                    restoreSelected: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDeleteSelected: { model.grid.requestPermanentDeleteSelected() },
                    requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                )
            )
        }
    }

    /// Album, tag, and duplicate-review destinations own their search and
    /// actions in their own toolbar items. Leaving the photo-browser toolbar
    /// in place there created two searches with different scopes and exposed
    /// filters, view modes, and sorting that did not describe the page.
    private var usesContextWorkspaceToolbar: Bool {
        switch model.sidebarSelection {
        case .albums, .tags, .duplicates:
            true
        default:
            false
        }
    }

    private var feedbackOverlay: some View {
        VStack(spacing: 0) {
            statusFeedback
            Spacer(minLength: 0)
            importSessionFeedback
            exportFeedback
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
    }

    @ViewBuilder
    private var statusFeedback: some View {
        VStack(spacing: Spacing.sm) {
            // Persistent storage failures take precedence over transient toasts.
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .transition(MotionTransitions.topStatus)
            } else if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction,
                    action: toast.action
                )
                .id(toast.id)
                .transition(MotionTransitions.topStatus)
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.storageErrorMessage
        )
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.toastQueue.first?.id
        )
    }

    @ViewBuilder
    private var importSessionFeedback: some View {
        Group {
            if mode.contentMode == .library {
                if let progress = model.importVM.importProgress {
                    ImportProgressBanner(
                        progress: progress,
                        onCancel: { model.importVM.cancelImport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                } else if let report = model.importVM.lastImportReport, report.failedCount > 0 {
                    ImportSessionBanner(
                        report: report,
                        onContinueOrganizing: report.importedCount > 0
                            ? { model.sidebarSelection = .unfiled }
                            : nil,
                        onDismiss: dismissImportSessionBanner
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.importVM.importProgress != nil
        )
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.importVM.lastImportReport?.id
        )
    }

    @ViewBuilder
    private var exportFeedback: some View {
        // The `Group` is load-bearing: modifiers cannot be chained onto a bare
        // `if` statement inside a ViewBuilder — `.animation` attached to one has
        // no contextual type and fails to compile.
        Group {
            if mode.contentMode == .library {
                if let progress = model.grid.exportProgress {
                    ExportProgressBanner(
                        progress: progress,
                        onCancel: { model.grid.cancelExport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.grid.exportProgress != nil
        )
    }

    private func dismissImportSessionBanner() {
        model.importVM.lastImportReport = nil
    }

    private var shouldUseBatchInspectorDrawer: Bool {
        guard isBatchInspectorPresented, mode.contentMode == .library else { return false }
        if let isBatchInspectorDrawerPresented {
            return isBatchInspectorDrawerPresented
        }
        return LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true
        )
    }

    private var shouldPresentFloatingBatchInspector: Bool {
        isBatchInspectorPresented && mode.contentMode == .library && !shouldUseBatchInspectorDrawer
    }

    private func updateAvailableWorkspaceWidth(_ width: CGFloat) {
        // Ignore sub-point resize noise. Without this guard a live window drag
        // repeatedly asks SwiftUI to reconsider an unchanged inspector route,
        // which can make the canvas feel less settled at the breakpoint.
        guard width.isFinite, width > 0,
              abs(availableWorkspaceWidth - width) >= 0.5 else { return }
        availableWorkspaceWidth = width
        synchronizeBatchInspectorPresentation()
    }

    private func synchronizeBatchInspectorPresentation() {
        guard isBatchInspectorPresented, mode.contentMode == .library else {
            isBatchInspectorDrawerPresented = nil
            return
        }
        // GeometryReader may momentarily report zero while the split view is
        // being installed. Preserve the previous route until a real width is
        // available, preventing a spurious panel hop during window setup.
        guard availableWorkspaceWidth > 0 else { return }
        let shouldUseDrawer = LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true,
            isCurrentlyShown: isBatchInspectorDrawerPresented
        )
        guard isBatchInspectorDrawerPresented != shouldUseDrawer else { return }
        isBatchInspectorDrawerPresented = shouldUseDrawer
    }

    private func batchInspectorContent(showsHeader: Bool) -> some View {
        BatchPhotoInfoInspectorView(
            photos: model.grid.selectedPhotosInVisible,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            onSetRating: { model.grid.batchSetRating($0) },
            onSetCaptureDate: { date in
                _ = model.grid.updateCaptureDate(for: model.grid.selectedPhotosInVisible, to: date)
            },
            onSetTagMembership: { tag, shouldContain in
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { album, shouldContain in
                model.grid.batchSetAlbumMembership(album, shouldBelong: shouldContain)
            },
            showsHeader: showsHeader,
            onClose: { isBatchInspectorPresented = false }
        )
    }

    private func addCurrentTriagePhoto(to album: Folder) {
        guard model.sidebarSelection == .unfiled,
              let current = model.grid.immersivePhoto else { return }
        let photos = model.grid.visiblePhotos
        let currentIndex = photos.firstIndex(where: { $0.id == current.id })
        let nextPhoto: Photo? = {
            guard let currentIndex else { return nil }
            if currentIndex + 1 < photos.count {
                return photos[currentIndex + 1]
            }
            if currentIndex > 0 {
                return photos[currentIndex - 1]
            }
            return nil
        }()

        model.grid.selection = model.grid.selection.selectingSingle(current.id)
        model.grid.batchAdd(to: album)

        if let nextPhoto,
           model.grid.visiblePhotos.contains(where: { $0.id == nextPhoto.id }) {
            model.grid.enterImmersive(nextPhoto)
        } else {
            model.grid.exitImmersive()
        }
    }

}

/// Preserves the Library's collection canvas when batch details are opened in
/// a compact main window. The drawer uses the same 320pt readable measure as
/// the Viewer inspector, but yields before the Library's 500pt detail area is
/// compressed below its own minimum.
nonisolated enum LibraryInspectorPresentationPolicy {
    static let drawerCollapseWidth = LayoutMetrics.mainContentMinWidth + PhotoInfoInspectorMetrics.idealWidth
    static let presentationHysteresis: CGFloat = 24

    static func shouldShowDrawer(
        availableWidth: CGFloat,
        isRequested: Bool,
        isCurrentlyShown: Bool? = nil
    ) -> Bool {
        guard isRequested, !availableWidth.isNaN else { return false }
        let threshold: CGFloat
        switch isCurrentlyShown {
        case true:
            threshold = drawerCollapseWidth - presentationHysteresis
        case false:
            threshold = drawerCollapseWidth + presentationHysteresis
        case nil:
            threshold = drawerCollapseWidth
        }
        return availableWidth >= threshold
    }
}
