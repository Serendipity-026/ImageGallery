import AppKit
import SwiftUI

extension PhotoDetailView {
    var shouldShowInspector: Bool {
        presentationContext.permitsMetadataActions && viewModel.isInspectorOpen
    }

    /// Metadata stays in an embedded column beside the viewer canvas.
    var trailingInspectorDrawer: some View {
        photoInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(Surface.chrome)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Surface.separator)
                    .frame(width: 1)
                    .accessibilityHidden(true)
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }

    func photoInspectorContent(showsHeader: Bool) -> some View {
        PhotoInfoInspectorView(
            photo: viewModel.currentPhoto,
            metadata: viewModel.currentPhoto.flatMap { metadataByPhotoID[$0.id] },
            pdfPageCount: PhotoInfoInspectorPresentation.pdfPageCount(
                currentURL: viewModel.currentPhoto?.fileURL,
                loadedURL: pdfPagePositionURL,
                position: pdfPagePosition
            ),
            albumNames: viewModel.currentPhoto.flatMap { albumNamesByPhotoID[$0.id] } ?? [],
            albums: albums,
            albumIDs: viewModel.currentPhoto.flatMap { albumIDsByPhotoID[$0.id] } ?? [],
            tags: tags,
            showsHeader: showsHeader,
            isEditingText: $isInspectorTextEditing,
            onRename: onRename,
            onSetRating: onRating,
            onSetColorLabel: onSetColorLabel,
            onUpdateNote: onUpdateNote,
            onUpdateCaptureDate: onUpdateCaptureDate,
            onSetTagMembership: onSetTagMembership,
            onSetAlbumMembership: onSetAlbumMembership,
            onClose: {
                // End the field editor now, rather than keeping keyboard input
                // in the invisible drawer until its closing animation ends.
                if isInspectorTextEditing,
                   let window = NSApp.keyWindow,
                   MainWindowKeyboardFocusPolicy.isTextInputResponder(window.firstResponder) {
                    window.makeFirstResponder(nil)
                }
                viewModel.isInspectorOpen = false
            }
        )
    }
}

