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
            .background(Surface.WorkspaceLayer.inspector)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Surface.WorkspaceLayer.boundary)
                    .frame(width: 1)
                    .accessibilityHidden(true)
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }

    func photoInspectorContent(showsHeader: Bool) -> some View {
        PhotoInfoInspectorView(
            photo: viewModel.currentPhoto,
            scrollMemory: inspectorScrollMemory,
            metadata: viewModel.currentPhoto.flatMap { metadataByPhotoID[$0.id] },
            pdfPageCount: PhotoInfoInspectorPresentation.pdfPageCount(
                currentURL: viewModel.currentPhoto?.fileURL,
                loadedURL: pdfPagePositionURL,
                position: pdfPagePosition
            ),
            playbackInfo: isPlayableMedia && playbackFileInfo?.url == viewModel.currentPhoto?.fileURL
                ? playbackFileInfo : nil,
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
            onClose: { viewModel.isInspectorOpen = false }
        )
    }
}
