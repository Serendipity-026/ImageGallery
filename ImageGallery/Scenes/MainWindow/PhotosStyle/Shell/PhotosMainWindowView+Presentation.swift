//
//  PhotosMainWindowView+Presentation.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    /// Reserves the same trailing space and visual treatment as Viewer details.
    var filterInspectorDrawer: some View {
        FilterPanelView(
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                model.grid.showingNewSmartFolderSheet = true
                showingFilter = false
            },
            onClose: { showingFilter = false },
            isSidebar: true
        )
        .frame(width: PhotoInfoInspectorMetrics.idealWidth)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .fill(reduceTransparency ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.regularMaterial))
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(.primary.opacity(increaseContrastOverride ? 0.9 : 0.12), lineWidth: increaseContrastOverride ? BorderWidth.standard : 1)
        }
        .shadow(color: Elevation.elevated.color, radius: Elevation.elevated.radius, x: Elevation.elevated.x, y: Elevation.elevated.y)
        .padding(Spacing.md)
        .frame(width: PhotoInfoInspectorMetrics.floatingDrawerWidth)
        .frame(maxHeight: .infinity)
    }

    /// Batch edits use the same edge-attached inspector treatment as Viewer
    /// details. Keeping it flush with the window's trailing edge lets the
    /// system material and divider establish hierarchy without introducing a
    /// second floating-card language beside the Library grid.
    var batchInspectorDrawer: some View {
        batchInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(.regularMaterial)
            .overlay(alignment: .leading) {
                Divider()
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }

    var shouldUseBatchInspectorDrawer: Bool {
        guard isBatchInspectorPresented, mode.contentMode == .library else { return false }
        if let isBatchInspectorDrawerPresented {
            return isBatchInspectorDrawerPresented
        }
        return LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true
        )
    }

    var shouldPresentFloatingBatchInspector: Bool {
        isBatchInspectorPresented && mode.contentMode == .library && !shouldUseBatchInspectorDrawer
    }

    func updateAvailableWorkspaceWidth(_ width: CGFloat) {
        // Ignore sub-point resize noise. Without this guard a live window drag
        // repeatedly asks SwiftUI to reconsider an unchanged inspector route,
        // which can make the canvas feel less settled at the breakpoint.
        guard width.isFinite, width > 0,
              abs(availableWorkspaceWidth - width) >= 0.5 else { return }
        availableWorkspaceWidth = width
        synchronizeBatchInspectorPresentation()
    }

    func synchronizeBatchInspectorPresentation() {
        guard isBatchInspectorPresented, mode.contentMode == .library else {
            isBatchInspectorDrawerPresented = nil
            return
        }
        // GeometryReader may momentarily report zero while the split view is
        // being installed. Preserve the previous route until a real width is
        // available, preventing a spurious panel hop during window setup.
        guard availableWorkspaceWidth > 0 else { return }
        let shouldUseDrawer = LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true,
            isCurrentlyShown: isBatchInspectorDrawerPresented
        )
        guard isBatchInspectorDrawerPresented != shouldUseDrawer else { return }
        isBatchInspectorDrawerPresented = shouldUseDrawer
    }

    func batchInspectorContent(showsHeader: Bool) -> some View {
        BatchPhotoInfoInspectorView(
            photos: model.grid.selectedPhotosInVisible,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            onSetRating: { model.grid.batchSetRating($0) },
            onSetColorLabel: { model.grid.batchSetColorLabel($0) },
            onSetCaptureDate: { date in
                _ = model.grid.updateCaptureDate(for: model.grid.selectedPhotosInVisible, to: date)
            },
            onSetTagMembership: { tag, shouldContain in
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { album, shouldContain in
                model.grid.batchSetAlbumMembership(album, shouldBelong: shouldContain)
            },
            showsHeader: showsHeader,
            onClose: { isBatchInspectorPresented = false }
        )
    }

    func addCurrentTriagePhoto(to album: Folder) {
        guard model.sidebarSelection == .unfiled,
              let current = model.grid.immersivePhoto else { return }
        let photos = model.grid.visiblePhotos
        let currentIndex = photos.firstIndex(where: { $0.id == current.id })
        let nextPhoto: Photo? = {
            guard let currentIndex else { return nil }
            if currentIndex + 1 < photos.count {
                return photos[currentIndex + 1]
            }
            if currentIndex > 0 {
                return photos[currentIndex - 1]
            }
            return nil
        }()

        model.grid.selection = model.grid.selection.selectingSingle(current.id)
        model.grid.batchAdd(to: album)

        if let nextPhoto,
           model.grid.visiblePhotos.contains(where: { $0.id == nextPhoto.id }) {
            model.grid.enterImmersive(nextPhoto)
        } else {
            model.grid.exitImmersive()
        }
    }

}

/// Preserves the Library's collection canvas when batch details are opened in
/// a compact main window. The drawer uses the same 320pt readable measure as
/// the Viewer inspector, but yields before the Library's 500pt detail area is
/// compressed below its own minimum.
nonisolated enum LibraryInspectorPresentationPolicy {
    static let drawerCollapseWidth = LayoutMetrics.mainContentMinWidth + PhotoInfoInspectorMetrics.idealWidth
    static let presentationHysteresis: CGFloat = 24

    static func shouldShowDrawer(
        availableWidth: CGFloat,
        isRequested: Bool,
        isCurrentlyShown: Bool? = nil
    ) -> Bool {
        guard isRequested, !availableWidth.isNaN else { return false }
        let threshold: CGFloat
        switch isCurrentlyShown {
        case true:
            threshold = drawerCollapseWidth - presentationHysteresis
        case false:
            threshold = drawerCollapseWidth + presentationHysteresis
        case nil:
            threshold = drawerCollapseWidth
        }
        return availableWidth >= threshold
    }
}
