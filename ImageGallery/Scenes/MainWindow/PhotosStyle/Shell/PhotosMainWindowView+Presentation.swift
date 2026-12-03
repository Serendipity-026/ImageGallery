//
//  PhotosMainWindowView+Presentation.swift
//  ImageGallery
//

import AppKit
import SwiftUI

extension PhotosMainWindowView {
    /// Reserves the same trailing space and visual treatment as Viewer details.
    /// The width is injected so the compact route can reuse the exact same
    /// panel inside an overlay instead of rebuilding its content.
    func filterInspectorDrawer(width: CGFloat = PhotoInfoInspectorMetrics.idealWidth) -> some View {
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
            scopeTitle: model.grid.currentViewTitle,
            resultCount: model.grid.visiblePhotos.count,
            isSearchUpdating: model.grid.searchText != model.grid.presentedSearchText,
            isDocumentScope: model.sidebarSelection == .media(.document),
            scopedSmartFilter: model.grid.smartFolderFilter,
            onRemoveUnavailableSmartConditions: { model.removeUnavailableConditionsFromCurrentSmartFolder() },
            isSidebar: true
        )
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(Surface.chrome)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Surface.separator)
                .frame(width: 1)
                .accessibilityHidden(true)
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        // Both the inline drawer and the compact overlay reuse this view, so
        // focus and Escape live here instead of only on the overlay wrapper.
        .focusable()
        .focused($isFilterOverlayFocused)
        .focusEffectDisabled()
        .onExitCommand { showingFilter = false }
        .onAppear {
            if filterOverlayPreviousResponder == nil {
                filterOverlayPreviousResponder = NSApp.keyWindow?.firstResponder
            }
            Task { @MainActor in
                isFilterOverlayFocused = true
            }
        }
        .onDisappear {
            if let responder = filterOverlayPreviousResponder {
                NSApp.keyWindow?.makeFirstResponder(responder)
            }
            filterOverlayPreviousResponder = nil
            isFilterOverlayFocused = false
        }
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

    var shouldUseBatchInspectorDrawer: Bool {
        isBatchInspectorPresented && mode.contentMode == .library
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
/// Keeps the Library's default five-column rhythm intact before the filter
/// panel is allowed to take width away from the collection. In a compact
/// window the panel floats above the canvas instead of compressing it.
nonisolated enum FilterInspectorPresentationPolicy {
    static let drawerWidth = PhotoInfoInspectorMetrics.idealWidth
    static let preferredColumnCount = 5
    /// Mirrors `NativePhotoGridPresentation.spacing` and the collection view's
    /// 16pt leading/trailing section insets. They are intentionally local here
    /// so the policy can be evaluated without constructing a layout context.
    static let gridSpacing: CGFloat = 8
    static let gridHorizontalInsets: CGFloat = 32

    static func inlineMinimumDetailWidth(thumbnailSize: CGFloat) -> CGFloat {
        let columns = CGFloat(preferredColumnCount)
        let gridWidth = columns * thumbnailSize
            + (columns - 1) * gridSpacing
            + gridHorizontalInsets
        return drawerWidth + gridWidth
    }

    static func shouldPresentInline(
        availableDetailWidth: CGFloat,
        thumbnailSize: CGFloat
    ) -> Bool {
        guard availableDetailWidth.isFinite, availableDetailWidth > 0,
              thumbnailSize.isFinite, thumbnailSize > 0 else { return false }
        return availableDetailWidth >= inlineMinimumDetailWidth(thumbnailSize: thumbnailSize)
    }
}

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
