import SwiftUI

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    @Binding var isDropTargeted: Bool

    let photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    var body: some View {
        if model.grid.immersivePhotoID != nil {
            immersivePhotoStack
        } else {
            contentModeView
        }
    }

    private var immersivePhotoStack: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.visiblePhotos,
            commandTokens: photoDetailCommands,
            onDismiss: { model.grid.exitImmersive() },
            onDelete: { photo in
                model.immersiveDelete(photo: photo)
                model.grid.exitImmersive()
            },
            onError: { message in model.showToast(message, type: .error) },
            onFavorite: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(photo.isFavoriteComputed ? 0 : 5)
            },
            onRating: { photo, rating in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(rating)
            }
        )
    }

    @ViewBuilder
    private var contentModeView: some View {
        switch model.viewMode {
        case .grid:
            gridView
        case .list:
            listOrTimelineView(kind: .list)
        case .timeline:
            listOrTimelineView(kind: .timeline)
        @unknown default:
            gridView
        }
    }

    private var gridView: some View {
        PhotosLibraryGrid(
            photos: model.grid.visiblePhotos,
            selection: Binding(get: { model.grid.selection }, set: { model.grid.selection = $0 }),
            thumbnailSize: model.grid.thumbnailSize,
            spacing: model.settings.thumbnailSpacing,
            useAsyncThumbnails: model.settings.asyncThumbnailCache,
            isDropTargeted: $isDropTargeted,
            onDrop: onDrop,
            onTap: { model.grid.handleTap($0) },
            onDoubleTap: onPhotoDoubleTap,
            onDelete: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.handleDelete()
            },
            onRevealInFinder: { photo in
                NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
            }
        )
    }

    private func listOrTimelineView(kind: PhotoListOrTimelineKind) -> some View {
        PhotoListOrTimelinePane(
            selection: Binding(get: { model.grid.selection }, set: { model.grid.selection = $0 }),
            folder: model.grid.currentFolder,
            tag: model.grid.currentTag,
            searchText: model.grid.searchText,
            filterUnfiled: model.grid.filterUnfiled,
            filterDuplicates: model.grid.filterDuplicates,
            filterRecent7Days: model.grid.filterRecent7Days,
            filterLargeFiles: model.grid.filterLargeFiles,
            filterInTrash: model.grid.filterInTrash,
            selectedFolderIDs: model.filterState.folders,
            selectedTagIDs: model.filterState.tags,
            selectedShapes: model.filterState.shapes,
            filterMinRating: model.filterState.minRating,
            sortOption: model.grid.sortOption,
            photos: model.grid.visiblePhotos,
            kind: kind,
            onTap: { model.grid.handleTap($0) },
            onDoubleTap: onPhotoDoubleTap
        )
    }
}
