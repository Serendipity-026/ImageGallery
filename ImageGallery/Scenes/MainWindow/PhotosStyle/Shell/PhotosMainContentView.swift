import SwiftUI

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool

    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    var body: some View {
        switch mode.contentMode {
        case .viewer:
            immersivePhotoStack
        case .library:
            contentModeView
        }
    }

    private var immersivePhotoStack: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.visiblePhotos,
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented,
            onDismiss: { model.grid.exitImmersive() },
            onPrevious: { model.grid.goPrev() },
            onNext: { model.grid.goNext() },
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
            },
            onUpdateNote: { photo, note in
                model.grid.updateNote(for: photo, to: note)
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
        let photos = model.grid.visiblePhotos
        let toolbarActions = NativePhotosToolbarActions.make(for: model)
        return GeometryReader { proxy in
            ZStack {
                NativePhotosCollectionGrid(
                    layoutState: gridLayoutState,
                    viewportWidth: proxy.size.width,
                    photos: photos,
                    selection: Binding(
                        get: { model.grid.selection },
                        set: {
                            model.grid.keyboardFocusedPhotoID = nil
                            model.grid.selection = $0
                        }
                    ),
                    thumbnailSize: model.grid.thumbnailSize,
                    spacing: model.settings.thumbnailSpacing,
                    cornerRadius: model.settings.thumbnailCornerRadius,
                    showFilename: model.settings.showFilename,
                    showRatingBadge: model.settings.showFavoriteBadge,
                    thumbnailCacheQuality: ThumbnailCacheQuality(rawValue: model.settings.thumbnailCacheQuality) ?? .defaultValue,
                    thumbnailRefreshTokens: model.grid.thumbnailRefreshTokens,
                    thumbnailRefreshRevision: model.grid.thumbnailRefreshRevision,
                    visiblePhotosRevision: model.grid.visiblePhotosRevision,
                    unavailablePhotoIDs: model.unavailablePhotoIDs,
                    keyboardFocusedPhotoID: model.grid.keyboardFocusedPhotoID,
                    onKeyboardFocusChange: { model.grid.keyboardFocusedPhotoID = $0 },
                    isDropTargeted: $isDropTargeted,
                    onDrop: onDrop,
                    onDoubleTap: onPhotoDoubleTap,
                    contextMenuActions: NativePhotoContextMenuActions(
                        albums: model.grid.folders.map {
                            NativePhotoContextMenuAlbum(id: $0.id, name: $0.name, iconName: $0.icon)
                        },
                        prepareSelection: { photo in
                            if !model.grid.selection.selectedIDs.contains(photo.id) {
                                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                            }
                        },
                        isSelectionFavorited: {
                            let selected = model.grid.selectedPhotosInVisible
                            return !selected.isEmpty && selected.allSatisfy(\.isFavoriteComputed)
                        },
                        commonSelectionRating: {
                            let ratings = Set(model.grid.selectedPhotosInVisible.map(\.rating))
                            return ratings.count == 1 ? ratings.first : nil
                        },
                        favoriteSelection: toolbarActions.favoriteSelection,
                        setSelectionRating: toolbarActions.setSelectionRating,
                        rotateSelectionLeft: toolbarActions.rotateSelectionLeft,
                        rotateSelectionRight: toolbarActions.rotateSelectionRight,
                        shareSelection: toolbarActions.shareSelection,
                        moveSelectionToAlbum: { folderID in
                            let folder = folderID.flatMap { id in
                                model.grid.folders.first(where: { $0.id == id })
                            }
                            model.grid.batchMove(to: folder)
                        },
                        showInfo: { photo in
                            model.grid.enterImmersive(photo)
                            photoDetailCommands.toggleInspector += 1
                        },
                        revealSelectionInFinder: toolbarActions.revealSelectionInFinder,
                        deleteSelection: toolbarActions.deleteSelection
                    ),
                    onRelink: { photo in
                        model.relinkUnavailablePhoto(photo)
                    }
                )

                if photos.isEmpty {
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: LayoutMetrics.gridEmptyStateIcon))
                            .foregroundStyle(.tertiary)
                        Text(Copy.emptyNoPhotosYet)
                            .font(.title3.weight(.semibold))
                        Text(Copy.emptyGridHint)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .allowsHitTesting(false)
                }
            }
        }
    }

    private func listOrTimelineView(kind: PhotoListOrTimelineKind) -> some View {
        PhotoListOrTimelinePane(
            selection: Binding(get: { model.grid.selection }, set: { model.grid.selection = $0 }),
            searchText: model.grid.searchText,
            photos: model.grid.visiblePhotos,
            kind: kind,
            onTap: { model.grid.handleTap($0) },
            onDoubleTap: onPhotoDoubleTap
        )
    }
}
