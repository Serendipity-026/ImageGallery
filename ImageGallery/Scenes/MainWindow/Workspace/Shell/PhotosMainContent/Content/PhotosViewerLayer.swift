//
//  PhotosViewerLayer.swift
//  ImageGallery
//
//  Immersive viewer stack mounted above the retained browsing layer while the
//  Viewer content mode is presented.
//

import SwiftUI

struct PhotosViewerLayer: View {
    @Bindable var model: ContentViewModel
    let photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let sharedTransition: PhotoViewerTransitionState
    let viewerOpacity: Double
    let onDismiss: () -> Void
    let onDeletePhoto: (Photo) -> Void
    let onRename: (Photo) -> Void

    var body: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.immersivePhotos,
            configuration: PhotoDetailConfiguration(
                metadataByPhotoID: model.grid.metadataByPhotoID,
                albumNamesByPhotoID: model.grid.albumIndex.albumNamesByPhotoID,
                albums: model.grid.folders,
                albumIDsByPhotoID: model.grid.albumIndex.albumIDsByPhotoID,
                tags: model.grid.allTags,
                presentationContext: model.sidebarSelection == .recentlyDeleted ? .recentlyDeleted : .library,
                onDismiss: { onDismiss() },
                onPrevious: { model.grid.goPrev() },
                onNext: { model.grid.goNext() },
                onDelete: { photo in
                    if model.sidebarSelection == .recentlyDeleted {
                        model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                        model.grid.removalCoordinator.requestPermanentDeleteSelected()
                    } else {
                        onDeletePhoto(photo)
                    }
                },
                onRestore: { photo in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.removalCoordinator.restoreSelectedFromTrash()
                },
                onError: { message in model.showToast(message, type: .error) },
                onRename: { onRename($0) },
                onRating: { photo, rating in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.metadataEditor.batchSetRating(rating)
                },
                onSetColorLabel: { photo, color in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.metadataEditor.batchSetColorLabel(color)
                },
                onUpdateNote: { photo, note in
                    model.grid.metadataEditor.updateNote(for: photo, to: note)
                },
                onUpdateCaptureDate: { photo, date in
                    model.grid.metadataEditor.updateCaptureDate(for: photo, to: date)
                },
                onSetTagMembership: { photo, tag, shouldContain in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    _ = model.grid.metadataEditor.batchSetTagMembership(tag, shouldContain: shouldContain)
                },
                onSetAlbumMembership: { photo, album, shouldContain in
                    model.grid.setAlbumMembership(for: [photo], album: album, shouldBelong: shouldContain)
                }
            ),
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Surface.contentCanvas)
        .opacity(viewerOpacity)
        .allowsHitTesting(!sharedTransition.isFlying)
    }
}
