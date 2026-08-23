import SwiftData
import SwiftUI

extension MainWindowFocusedActions {
    @MainActor
    static func make(from configuration: MainWindowFocusedActionsConfiguration) -> Self {
        make(
            model: configuration.model,
            modelContext: configuration.modelContext,
            folders: configuration.folders,
            selection: configuration.selection,
            photoDetailCommands: configuration.photoDetailCommands,
            focusSearch: configuration.focusSearch,
            actions: configuration.actions
        )
    }

    @MainActor
    static func make(
        model: ContentViewModel,
        modelContext: ModelContext,
        folders: [Folder],
        selection: SelectionState,
        photoDetailCommands: Binding<PhotoDetailCommandTokens>,
        focusSearch: @escaping @MainActor () -> Void,
        actions: MainWindowBodyActions
    ) -> Self {
        let zoomAvailability = MainWindowZoomAvailability.resolve(
            thumbnailSize: model.grid.thumbnailSize,
            isViewer: model.grid.immersivePhotoID != nil
        )
        let favoriteScope = model.grid.immersivePhoto.map { [$0] } ?? model.grid.selectedPhotosInVisible
        let favoriteActionTitle = !favoriteScope.isEmpty && favoriteScope.allSatisfy(\.isFavorite)
            ? Copy.contextMenuUnfavorite
            : Copy.contextMenuFavorite
        return Self(
            importPhotos: actions.onImport,
            exportPhotos: actions.onExport,
            focusSearch: focusSearch,
            openRecentPhoto: { url in
                model.grid.openRecentPhoto(at: url)
            },
            newFolder: actions.onNewFolder,
            newTag: actions.onNewTag,
            batchRename: {
                guard !selection.isEmpty else { return }
                model.grid.showingBatchRenameSheet = true
            },
            share: {
                guard !model.grid.shouldThrottleShareRequest() else { return }
                let urls = model.grid.shareSelectedURLs()
                guard !urls.isEmpty else { return }
                model.grid.sharingURLs = urls
            },
            emptyTrash: actions.onEmptyTrash,
            deletePhotos: actions.onDelete,
            deselectAll: actions.onSelectionEscape,
            speakSelection: { model.grid.speakSelection() },
            markup: { model.grid.showingMarkupSheet = true },
            previousPhoto: { model.grid.goPrev() },
            nextPhoto: { model.grid.goNext() },
            toggleInspector: { photoDetailCommands.wrappedValue.toggleInspector += 1 },
            rotateLeft: { model.grid.rotateSelected(clockwise: false) },
            rotateRight: { model.grid.rotateSelected(clockwise: true) },
            revealInFinder: {
                if let photo = model.grid.immersivePhoto {
                    PhotosFinderRevealAction.reveal(photo.fileURL)
                    return
                }
                let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map(\.fileURL)
                PhotosFinderRevealAction.reveal(urls)
            },
            favoritePhotos: {
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.favorite += 1
                    return
                }
                model.grid.batchToggleFavorite()
            },
            setAlbumMembership: { folderID, shouldBelong in
                guard let targetFolder = folders.first(where: { $0.id == folderID }) else { return }
                if let photo = model.grid.immersivePhoto {
                    model.grid.setAlbumMembership(
                        for: [photo],
                        album: targetFolder,
                        shouldBelong: shouldBelong
                    )
                    return
                }
                if shouldBelong {
                    model.grid.batchAdd(to: targetFolder)
                } else {
                    model.grid.batchRemove(from: targetFolder)
                }
            },
            zoomIn: {
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.zoomIn += 1
                } else {
                    actions.onZoomIn()
                }
            },
            zoomOut: {
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.zoomOut += 1
                } else {
                    actions.onZoomOut()
                }
            },
            resetZoom: {
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.resetZoom += 1
                } else {
                    actions.onResetZoom()
                }
            },
            actualSize: {
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.actualSize += 1
                }
            },
            resetFilters: actions.onResetFilters,
            setRating: { rating in
                if model.grid.immersivePhotoID != nil {
                    photoDetailCommands.wrappedValue.ratingValue = rating
                    photoDetailCommands.wrappedValue.rating += 1
                } else {
                    actions.onSetRating(rating)
                }
            },
            toggleSortDirection: actions.onToggleSortDirection,
            clearRating: { model.grid.batchSetRating(0) },
            canBatchRename: !model.grid.selectedPhotosInVisible.isEmpty,
            canExport: !model.grid.selectedPhotosInVisible.isEmpty,
            canShare: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.singleSelectedPhoto != nil,
            canFocusSearch: model.grid.immersivePhotoID == nil && model.sidebarSelection != .recentlyDeleted,
            canEmptyTrash: model.grid.trashedCount > 0,
            canDelete: selection.hasSelection || model.grid.immersivePhotoID != nil,
            canDeselectAll: selection.hasSelection,
            canSpeakSelection: !model.grid.selectedPhotosInVisible.isEmpty,
            canMarkup: model.grid.resolvedSingle != nil,
            canPreviousPhoto: model.grid.canPrev,
            canNextPhoto: model.grid.canNext,
            canToggleInspector: model.grid.immersivePhotoID != nil,
            canRotate: !model.grid.selectedPhotosInVisible.isEmpty,
            canRevealInFinder: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
            canFavorite: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
            favoriteActionTitle: favoriteActionTitle,
            canAddToAlbum: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
            canZoomIn: zoomAvailability.zoomIn,
            canZoomOut: zoomAvailability.zoomOut,
            canResetZoom: zoomAvailability.reset,
            canActualSize: model.grid.immersivePhotoID != nil,
            canSetRating: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
            canClearRating: !model.grid.selectedPhotosInVisible.isEmpty,
            albumMenuItems: folders.map { album in
                let selected = model.grid.immersivePhoto.map { [$0] } ?? model.grid.selectedPhotosInVisible
                let memberCount = selected.lazy.filter {
                    model.grid.albumIDsByPhotoID[$0.id]?.contains(album.id) == true
                }.count
                let state: MainWindowAlbumCommandItem.MembershipState =
                    memberCount == 0 ? .none : (memberCount == selected.count ? .all : .some)
                return MainWindowAlbumCommandItem(
                    id: album.id,
                    name: album.name,
                    iconName: album.icon,
                    membershipState: state
                )
            }
        )
    }
}
