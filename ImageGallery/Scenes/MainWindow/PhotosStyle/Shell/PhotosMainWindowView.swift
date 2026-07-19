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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        toolbarRoutedContent
        .onChange(of: model.grid.searchText) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .overlay(alignment: .top) {
            toastOverlay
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
        .animation(reduceMotion ? nil : Animations.springGentle, value: model.storageErrorMessage)
        .animation(reduceMotion ? nil : Animations.springGentle, value: model.toastQueue.first)
    }

    private var mainSplitView: some View {
        PhotosMainSplitView(
            model: model,
            mode: mode,
            gridLayoutState: model.grid.nativeGridLayoutState,
            isDropTargeted: $isDropTargeted,
            showSidebar: $showSidebar,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            photoDetailCommands: $photoDetailCommands,
            isViewerInspectorPresented: $isViewerInspectorPresented,
            onDrop: onDrop,
            onPhotoDoubleTap: onPhotoDoubleTap
        )
    }

    /// Branch at the View layer rather than inside ToolbarContentBuilder.
    /// On macOS a toolbar-content switch registers every branch with one
    /// customizable NSToolbar, allowing saved library items to survive a mode
    /// change. Distinct modifiers replace the toolbar host itself.
    @ViewBuilder
    private var toolbarRoutedContent: some View {
        switch mode.toolbarMode {
        case .library:
            mainSplitView.toolbar {
                LibraryToolbar(
                    thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                    sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                    viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                    filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                    showingFilter: $showingFilter,
                    folders: folders,
                    tags: tags,
                    selectedCount: model.grid.selection.selectedIDs.count,
                    isInDuplicatesMode: model.grid.filterDuplicates,
                    actions: .make(for: model),
                    searchText: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                    isSearchFocused: $isSearchFocused,
                    onSearchSubmit: { model.grid.recordRecentSearch(model.grid.searchText) },
                    zoomIn: { model.grid.zoomIn() },
                    zoomOut: { model.grid.zoomOut() }
                )
            }
        case .viewer:
            mainSplitView
                .toolbar {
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
                            rotateRight: { model.grid.rotateSelected(clockwise: true) }
                        ),
                        context: ViewerToolbarContext(
                            dateText: photo?.importedAt.formatted(date: .abbreviated, time: .omitted) ?? "—",
                            position: model.grid.immersiveIndex + 1,
                            total: model.grid.visiblePhotos.count,
                            isFavorite: photo?.isFavoriteComputed ?? false,
                            rating: photo?.rating ?? 0,
                            isInspectorPresented: isViewerInspectorPresented
                        ),
                        isEnabled: photo != nil
                    )
                }
        case .recycleBin:
            mainSplitView.toolbar {
                RecycleBinToolbar(
                    selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                    trashedCount: model.grid.trashedCount,
                    actions: RecycleBinToolbarActions(
                        restoreSelected: { model.grid.restoreSelectedFromTrash() },
                        permanentlyDeleteSelected: { model.grid.permanentDeleteSelected() },
                        requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                    )
                )
            }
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
            } else if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction
                )
            }
        }
        .padding(.top, Spacing.md)
    }

}
