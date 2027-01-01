import Foundation
import SwiftUI

extension PhotosMainContentView {

    var gridView: some View {
        let photos = model.grid.visiblePhotos
        return ZStack {
            NativePhotosCollectionGrid(
                    layoutState: gridLayoutState,
                    photos: photos,
                    selection: Binding(
                        get: { model.grid.selection },
                        set: {
                            model.grid.keyboardFocusedPhotoID = nil
                            model.grid.selection = $0
                        }
                    ),
                    thumbnailSize: model.grid.thumbnailSize,
                    spacing: AppRuntimeEnvironment.densitySample?.browser ?? model.settings.thumbnailSpacing,
                    cornerRadius: model.settings.thumbnailCornerRadius,
                    showFilename: model.settings.showFilename,
                    showKindBadges: model.settings.showKindBadges,
                    showImageKindBadges: model.settings.showImageKindBadges,
                    thumbnailCacheQuality: ThumbnailCacheQuality(rawValue: model.settings.thumbnailCacheQuality) ?? .defaultValue,
                    thumbnailRefreshTokens: model.grid.thumbnailRefreshTokens,
                    thumbnailRefreshRevision: model.grid.thumbnailRefreshRevision,
                    visiblePhotosRevision: model.grid.photoCache.visibleRevision,
                    unavailablePhotoIDs: model.unavailablePhotoIDs,
                    keyboardFocusedPhotoID: model.grid.keyboardFocusedPhotoID,
                    onDeleteCommand: { model.grid.handleDelete() },
                    scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                    onScrollAnchorChange: { id in
                        guard let id else { return }
                        model.grid.recordGridScroll(id)
                    },
                    onKeyboardFocusChange: { model.grid.keyboardFocusedPhotoID = $0 },
                    isDropTargeted: $isDropTargeted,
                    onDrop: onDrop,
                    onDoubleTap: { photo in
                        openPhoto(photo)
                    },
                    contextMenuActions: photoContextMenuActions,
                    onRelink: { photo in
                        model.fileAvailability.relinkUnavailablePhoto(photo)
                    }
            )
            // The collection view owns its own high-frequency layout and
            // snapshot changes. Do not let an unrelated parent animation
            // interpolate its rows during a filter or sidebar update.
            .transaction { transaction in
                transaction.animation = nil
            }

        }
    }

    var photoContextMenuActions: NativePhotoContextMenuActions {
        PhotoContextMenuActionsFactory.make(
            model: model,
            onOpenBatchInspector: { photoDetailCommands.openBatchInspector += 1 },
            onPresentViewerInspector: { isViewerInspectorPresented = true },
            requestRename: requestRename
        )
    }
}
