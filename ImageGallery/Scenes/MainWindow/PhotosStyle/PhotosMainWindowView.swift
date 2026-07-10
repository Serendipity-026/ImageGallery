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

    var body: some View {
        VStack(spacing: 0) {
            PhotosToolbar(
                showSidebar: $showSidebar,
                searchText: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                folders: folders,
                tags: tags,
                title: PhotosWindowTitleResolver.title(
                    for: model.sidebarSelection,
                    folders: folders,
                    tags: tags,
                    smartFolders: smartFolders
                ),
                selectedCount: model.grid.selection.selectedIDs.count,
                isInDuplicatesMode: model.grid.filterDuplicates,
                onSearchSubmit: { model.grid.recordRecentSearch($0) },
                onMergeDuplicates: { model.grid.keepNewestPerDuplicateGroup() },
                onRevealInFinder: revealSelectionInFinder,
                onRotateLeft: { model.grid.rotateSelected(clockwise: false) },
                onRotateRight: { model.grid.rotateSelected(clockwise: true) },
                onMarkup: { model.grid.showingMarkupSheet = true }
            )

            Divider()

            PhotosMainSplitView(
                model: model,
                isDropTargeted: $isDropTargeted,
                showSidebar: showSidebar,
                folders: folders,
                tags: tags,
                smartFolders: smartFolders,
                photoDetailCommands: photoDetailCommands,
                onDrop: onDrop,
                onPhotoDoubleTap: onPhotoDoubleTap
            )
        }
        .background(.bar)
        .overlay(alignment: .top) {
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .padding(.top, 56)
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

    private func revealSelectionInFinder() {
        let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map(\.fileURL)
        if !urls.isEmpty {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }
}
