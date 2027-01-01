//
//  PhotoContextMenuActionsFactory.swift
//  ImageGallery
//
//  Builds the grid/list context menu actions from the live selection and the
//  owning window's presentation hooks.
//

import Foundation

@MainActor
enum PhotoContextMenuActionsFactory {
    static func make(
        model: ContentViewModel,
        onOpenBatchInspector: @escaping () -> Void,
        onPresentViewerInspector: @escaping () -> Void,
        requestRename: @escaping (Photo) -> Void
    ) -> NativePhotoContextMenuActions {
        let toolbarActions = NativePhotosToolbarActions.make(for: model)
        let selected = model.grid.selectedPhotosInVisible
        return NativePhotoContextMenuActions(
            albums: PhotoSelectionContextPresentation.albums(
                folders: model.grid.folders,
                albumIDsByPhotoID: model.grid.albumIndex.albumIDsByPhotoID,
                selected: selected
            ),
            tags: PhotoSelectionContextPresentation.tags(
                allTags: model.grid.allTags,
                selected: selected
            ),
            batchScope: selected.count > 1 ? BatchRatingScope(
                count: selected.count,
                rating: BatchRatingScope.commonRating(selected)
            ) : nil,
            prepareSelection: { photo in
                guard !model.grid.selection.selectedIDs.contains(photo.id) else { return }
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
            },
            selectionContainsPhoto: { model.grid.selection.selectedIDs.contains($0.id) },
            photoIsInAlbum: { photo, albumID in
                model.grid.albumIndex.albumIDsByPhotoID[photo.id]?.contains(albumID) == true
            },
            photoHasTag: { photo, tagID in
                photo.tags.contains(where: { $0.id == tagID })
            },
            renamePhoto: { requestRename($0) },
            commonSelectionRating: {
                BatchRatingScope.commonRating(model.grid.selectedPhotosInVisible)
            },
            commonSelectionColorLabel: {
                PhotoSelectionColorLabel.from(model.grid.selectedPhotosInVisible.map(\.colorLabel))
            },
            setSelectionRating: toolbarActions.setSelectionRating,
            setSelectionColorLabel: { model.grid.metadataEditor.batchSetColorLabel($0) },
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
                _ = model.grid.metadataEditor.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            adjustCaptureDate: { model.grid.metadataEditor.presentCaptureDateEditor() },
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
                    onOpenBatchInspector()
                } else if model.grid.enterImmersive(photo) {
                    // The viewer is not mounted yet, so a toggle token would
                    // become its initial value and never trigger onChange.
                    onPresentViewerInspector()
                }
            },
            revealSelectionInFinder: toolbarActions.revealSelectionInFinder,
            isPhotoUnavailable: { model.unavailablePhotoIDs.contains($0.id) },
            relinkPhoto: { model.fileAvailability.relinkUnavailablePhoto($0) },
            deleteSelection: toolbarActions.deleteSelection
        )
    }
}
