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
        let photos = model.grid.visiblePhotos
        return ZStack {
            NativePhotosCollectionGrid(
                photos: photos,
                selection: Binding(get: { model.grid.selection }, set: { model.grid.selection = $0 }),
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
                isDropTargeted: $isDropTargeted,
                onDrop: onDrop,
                onDoubleTap: onPhotoDoubleTap,
                onDelete: { photo in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.handleDelete()
                },
                onRevealInFinder: { photo in
                    PhotosFinderRevealAction.reveal(photo.fileURL)
                },
                onRelink: { photo in
                    model.relinkUnavailablePhoto(photo)
                }
            )

            if photos.isEmpty {
                VStack(spacing: Spacing.md) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: LayoutMetrics.gridEmptyStateIcon))
                        .foregroundStyle(.tertiary)
                    Text("没有照片")
                        .font(.title3.weight(.semibold))
                    Text("拖入图片或调整筛选条件")
                        .foregroundStyle(.secondary)
                }
                .padding()
                .allowsHitTesting(false)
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
