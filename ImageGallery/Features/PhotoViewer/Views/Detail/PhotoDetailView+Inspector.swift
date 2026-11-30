import SwiftUI

extension PhotoDetailView {
    var shouldShowInspector: Bool {
        presentationContext.permitsMetadataActions && viewModel.isInspectorOpen
    }

    func shouldUseInspectorDrawer(for width: CGFloat) -> Bool {
        // Once a route has been selected, render from that stable decision.
        // The synchronizer updates it on normal resize events; keeping the
        // value here avoids a GeometryReader update bypassing the editing
        // guard and moving a focused text field to another presentation.
        if let isInspectorDrawerPresented {
            return isInspectorDrawerPresented
        }
        return ViewerPresentationPolicy.shouldShowInspector(
            availableWidth: width,
            isRequested: shouldShowInspector,
            isCurrentlyShown: nil
        )
    }

    func updateAvailableViewerWidth(_ width: CGFloat) {
        // Window drag can produce fractional-size callbacks that do not change
        // either the canvas or the responsive route. Ignore that measurement
        // noise so it cannot restart an otherwise settled presentation
        // animation near the inspector breakpoint.
        guard width.isFinite, width > 0,
              abs(availableViewerWidth - width) >= 0.5 else { return }
        availableViewerWidth = width
        synchronizeInspectorPresentation()
    }

    func synchronizeInspectorPresentation() {
        guard shouldShowInspector else {
            isInspectorDrawerPresented = nil
            return
        }
        // GeometryReader may transiently report zero while the host is being
        // installed. Preserve the undecided route until it has a real width.
        guard availableViewerWidth > 0 else { return }
        // Editing a metadata field is a continuity boundary. A resize can
        // change the desired route, but the actual re-parenting waits until
        // the current text interaction has finished.
        guard !isInspectorTextEditing else { return }
        let shouldUseDrawer = ViewerPresentationPolicy.shouldShowInspector(
            availableWidth: availableViewerWidth,
            isRequested: true,
            isCurrentlyShown: isInspectorDrawerPresented
        )
        guard isInspectorDrawerPresented != shouldUseDrawer else { return }
        isInspectorDrawerPresented = shouldUseDrawer
    }

    var shouldPresentFloatingInspector: Bool {
        shouldShowInspector && !shouldUseInspectorDrawer(for: availableViewerWidth)
    }

    /// The wide viewer keeps metadata in a restrained floating card rather
    /// than turning it into a second window column. It still reserves space
    /// in the HStack, so the photo and navigation controls never sit beneath
    /// interactive details; the inset, material, border, and soft shadow give
    /// the panel its original light floating presence.
    var trailingInspectorDrawer: some View {
        photoInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .fill(floatingInspectorSurfaceStyle)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(
                        .primary.opacity(floatingInspectorBorderOpacity),
                        lineWidth: floatingInspectorBorderWidth
                    )
            }
            .shadow(
                color: Elevation.elevated.color,
                radius: Elevation.elevated.radius,
                x: Elevation.elevated.x,
                y: Elevation.elevated.y
            )
            .padding(Spacing.md)
            .frame(width: PhotoInfoInspectorMetrics.floatingDrawerWidth)
            .frame(maxHeight: .infinity)
    }

    var floatingInspectorSurfaceStyle: AnyShapeStyle {
        reduceTransparency
            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
            : AnyShapeStyle(.regularMaterial)
    }

    var floatingInspectorBorderOpacity: Double {
        increaseContrastOverride ? 0.9 : 0.12
    }

    var floatingInspectorBorderWidth: CGFloat {
        increaseContrastOverride ? BorderWidth.standard : 1
    }

    func photoInspectorContent(showsHeader: Bool) -> some View {
        PhotoInfoInspectorView(
            photo: viewModel.currentPhoto,
            metadata: viewModel.currentPhoto.flatMap { metadataByPhotoID[$0.id] },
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

