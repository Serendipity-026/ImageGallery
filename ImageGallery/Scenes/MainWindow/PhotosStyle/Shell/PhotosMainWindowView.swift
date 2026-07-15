import SwiftUI

struct PhotosMainWindowView: View {
    @Bindable var model: ContentViewModel
    @Binding var showSidebar: Bool
    @Binding var isDropTargeted: Bool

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

    var body: some View {
        mainSplitView
        .toolbar {
            NativePhotosToolbar(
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
                onSearchSubmit: { model.grid.recordRecentSearch(model.grid.searchText) }
            )
        }
        .onChange(of: model.grid.searchText) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .overlay(alignment: .top) {
            toastOverlay
        }
        .animation(Animations.springGentle, value: model.storageErrorMessage)
        .animation(Animations.springGentle, value: model.toastQueue.first)
    }

    private var mainSplitView: some View {
        PhotosMainSplitView(
            model: model,
            isDropTargeted: $isDropTargeted,
            showSidebar: $showSidebar,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            photoDetailCommands: photoDetailCommands,
            onDrop: onDrop,
            onPhotoDoubleTap: onPhotoDoubleTap
        )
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
