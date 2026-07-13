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
            prompt: "搜索 #标签 @文件夹 rating:>=4"
        )
        .onSubmit(of: .search) {
            model.grid.recordRecentSearch(model.grid.searchText)
        }
        .overlay(alignment: .top) {
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .padding(.top, Spacing.md)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction
                )
                .padding(.top, Spacing.md)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(Animations.springGentle, value: model.storageErrorMessage)
        .animation(Animations.springGentle, value: model.toastQueue.first)
    }

}
