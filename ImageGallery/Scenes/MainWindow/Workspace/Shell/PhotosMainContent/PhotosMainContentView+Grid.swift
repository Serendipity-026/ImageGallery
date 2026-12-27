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
                    visiblePhotosRevision: model.grid.visiblePhotosRevision,
                    unavailablePhotoIDs: model.unavailablePhotoIDs,
                    keyboardFocusedPhotoID: model.grid.keyboardFocusedPhotoID,
                    onDeleteCommand: { model.grid.handleDelete() },
                    scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                    onScrollAnchorChange: { id in
                        guard let id else { return }
                        model.grid.scrollAnchorPhotoID = id.uuidString
                    },
                    onKeyboardFocusChange: { model.grid.keyboardFocusedPhotoID = $0 },
                    isDropTargeted: $isDropTargeted,
                    onDrop: onDrop,
                    onDoubleTap: { photo in
                        openPhoto(photo)
                    },
                    contextMenuActions: photoContextMenuActions,
                    onRelink: { photo in
                        model.relinkUnavailablePhoto(photo)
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

    /// Every browsing layout resolves contextual actions from the same live
    /// selection. A right-click on an unselected photo narrows selection to
    /// that photo; a right-click inside an existing multi-selection preserves
    /// the group for batch organization.
    var photoContextMenuActions: NativePhotoContextMenuActions {
        let toolbarActions = NativePhotosToolbarActions.make(for: model)
        let selected = model.grid.selectedPhotosInVisible
        return NativePhotoContextMenuActions(
            albums: PhotoSelectionContextPresentation.albums(
                folders: model.grid.folders,
                albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                selected: selected
            ),
            tags: PhotoSelectionContextPresentation.tags(
                allTags: model.grid.allTags,
                selected: selected
            ),
            batchScope: selected.count > 1 ? BatchRatingScope(
                count: selected.count,
                rating: selected.allSatisfy { $0.rating == selected[0].rating } ? selected[0].rating : nil
            ) : nil,
            prepareSelection: { photo in
                guard !model.grid.selection.selectedIDs.contains(photo.id) else { return }
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
            },
            selectionContainsPhoto: { model.grid.selection.selectedIDs.contains($0.id) },
            photoIsInAlbum: { photo, albumID in
                model.grid.albumIDsByPhotoID[photo.id]?.contains(albumID) == true
            },
            photoHasTag: { photo, tagID in
                photo.tags.contains(where: { $0.id == tagID })
            },
            renamePhoto: { requestRename($0) },
            commonSelectionRating: {
                let ratings = Set(model.grid.selectedPhotosInVisible.map(\.rating))
                return ratings.count == 1 ? ratings.first : nil
            },
            commonSelectionColorLabel: {
                PhotoSelectionColorLabel.from(model.grid.selectedPhotosInVisible.map(\.colorLabel))
            },
            setSelectionRating: toolbarActions.setSelectionRating,
            setSelectionColorLabel: { model.grid.batchSetColorLabel($0) },
            rotateSelectionLeft: toolbarActions.rotateSelectionLeft,
            rotateSelectionRight: toolbarActions.rotateSelectionRight,
            shareSelection: toolbarActions.shareSelection,
            setSelectionAlbumMembership: { folderID, shouldBelong in
                guard let folder = model.grid.folders.first(where: { $0.id == folderID }) else { return }
                if shouldBelong {
                    model.grid.batchAdd(to: folder)
                } else {
                    model.grid.batchRemove(from: folder)
                }
            },
            setSelectionTagMembership: { tagID, shouldContain in
                guard let tag = model.grid.allTags.first(where: { $0.id == tagID }) else { return }
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            adjustCaptureDate: { model.grid.presentCaptureDateEditor() },
            canSetSelectionAsAlbumCover: {
                model.grid.currentFolder != nil && model.grid.selectedPhotosInVisible.count == 1
            },
            setSelectionAsAlbumCover: { photo in
                guard let album = model.grid.currentFolder else { return }
                model.settings.albumCoverPhotoIDs[album.id.uuidString] = photo.id.uuidString
            },
            showInfo: { photo in
                guard LibraryMediaKind.isRenderableInViewer(photo.fileURL) else { return }
                if model.grid.selectedPhotosInVisible.count > 1 {
                    photoDetailCommands.openBatchInspector += 1
                } else if model.grid.enterImmersive(photo) {
                    // The viewer is not mounted yet, so a toggle token would
                    // become its initial value and never trigger onChange.
                    isViewerInspectorPresented = true
                }
            },
            revealSelectionInFinder: toolbarActions.revealSelectionInFinder,
            isPhotoUnavailable: { model.unavailablePhotoIDs.contains($0.id) },
            relinkPhoto: { model.relinkUnavailablePhoto($0) },
            deleteSelection: toolbarActions.deleteSelection
        )
    }
}

