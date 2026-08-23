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
    @State private var isViewerSidebarPresented = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        toolbarRoutedContent
        .onChange(of: model.grid.searchText) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .onChange(of: model.grid.selection.selectedIDs) { _, selectedIDs in
            if selectedIDs.count < 2 {
                isBatchInspectorPresented = false
            }
        }
        .onChange(of: photoDetailCommands.openBatchInspector) { _, _ in
            guard model.grid.selectedPhotosInVisible.count > 1 else { return }
            isBatchInspectorPresented = true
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
                dismissImportSessionBanner()
            }
        }
        .overlay(alignment: .top) {
            toastOverlay
        }
        .overlay(alignment: .bottom) {
            importSessionOverlay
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

            if isBatchInspectorPresented, mode.contentMode == .library {
                batchInspectorDrawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: isBatchInspectorPresented
        )
    }

    /// Batch edits use the same space-reserving drawer treatment as Viewer
    /// details. The Library grid remains visible and interactive in its own
    /// remaining column instead of sitting beneath a separate utility window.
    private var batchInspectorDrawer: some View {
        batchInspectorContent
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
            .padding(Spacing.md)
            .frame(width: PhotoInfoInspectorMetrics.idealWidth + Spacing.xl)
            .frame(maxHeight: .infinity)
    }

    @ToolbarContentBuilder
    private var routedToolbar: some ToolbarContent {
        switch mode.toolbarMode {
        case .library:
            LibraryToolbar(
                thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                showingFilter: $showingFilter,
                folders: folders,
                tags: tags,
                selectedCount: model.grid.selection.selectedIDs.count,
                isSelectionFavorited: {
                    let selected = model.grid.selectedPhotosInVisible
                    return !selected.isEmpty && selected.allSatisfy(\.isFavoriteComputed)
                }(),
                isInDuplicatesMode: model.grid.filterDuplicates,
                actions: .make(for: model, showSelectionInfo: {
                    guard model.grid.selectedPhotosInVisible.count > 1 else { return }
                    isBatchInspectorPresented = true
                }),
                searchText: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                isSearchFocused: $isSearchFocused,
                onSearchSubmit: { model.grid.recordRecentSearch(model.grid.searchText) },
                zoomIn: { model.grid.zoomIn() },
                zoomOut: { model.grid.zoomOut() }
            )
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
                    dateText: photo.map { model.grid.captureDate(for: $0).formatted(date: .abbreviated, time: .omitted) } ?? "—",
                    position: model.grid.immersiveIndex + 1,
                    total: model.grid.visiblePhotos.count,
                    isFavorite: photo?.isFavoriteComputed ?? false,
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented
                ),
                isEnabled: photo != nil,
                albums: folders,
                isTriageSession: model.sidebarSelection == .unfiled
            )
        case .recycleBin:
            RecycleBinToolbar(
                selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                trashedCount: model.grid.trashedCount,
                actions: RecycleBinToolbarActions(
                    restoreSelected: { model.grid.restoreSelectedFromTrash() },
                    permanentlyDeleteSelected: {
                        Task { @MainActor in await model.grid.permanentDeleteSelected() }
                    },
                    requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                )
            )
        }
    }

    private var toastOverlay: some View {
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
        .padding(.top, Spacing.md)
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
    private var importSessionOverlay: some View {
        if mode.contentMode == .library {
            if let progress = model.importVM.importProgress {
                ImportProgressBanner(
                    progress: progress,
                    onCancel: { model.importVM.cancelImport() }
                )
                .padding(.bottom, Spacing.lg)
            } else if let report = model.importVM.lastImportReport {
                ImportSessionBanner(
                    report: report,
                    onContinueOrganizing: report.importedCount > 0
                        ? { model.sidebarSelection = .unfiled }
                        : nil,
                    onDismiss: dismissImportSessionBanner
                )
                .padding(.bottom, Spacing.lg)
            }
        }
    }

    private func dismissImportSessionBanner() {
        model.importVM.lastImportReport = nil
    }

    private var batchInspectorContent: some View {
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
