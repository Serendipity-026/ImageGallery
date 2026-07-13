import SwiftUI

struct PhotosMainWindowView: View {
    @Bindable var model: ContentViewModel
    @Binding var showSidebar: Bool
    @Binding var isDropTargeted: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void
    let onToastDismiss: () -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    @State private var showingFilter = false

    var body: some View {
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
                actions: .make(for: model)
            )
        }
        .searchable(
            text: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
            placement: .toolbar,
            prompt: Copy.searchHint
        )
        .onSubmit(of: .search) {
            model.grid.recordRecentSearch(model.grid.searchText)
        }
        .onChange(of: model.grid.searchText) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.clearSelectionOnFilterChange()
        }
        .overlay(alignment: .top) {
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
        .animation(Animations.springGentle, value: model.storageErrorMessage)
        .animation(Animations.springGentle, value: model.toastQueue.first)
    }

}
