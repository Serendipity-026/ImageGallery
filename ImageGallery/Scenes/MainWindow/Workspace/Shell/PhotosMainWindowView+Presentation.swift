//
//  PhotosMainWindowView+Presentation.swift
//  ImageGallery
//

import AppKit
import SwiftUI

extension PhotosMainWindowView {
    var resolvedFilterInspectorWidth: CGFloat {
        FilterInspectorWidthPolicy.resolved(
            preferred: filterResizeWidth ?? CGFloat(model.settings.filterInspectorWidth),
            workspaceWidth: availableWorkspaceWidth,
            sidebarWidth: showSidebar ? PhotosSidebarWidthPolicy.clamp(model.sidebarColumnWidth) : 0
        )
    }

    /// Reserves the same trailing space and visual treatment as Viewer details.
    func filterInspectorDrawer(width: CGFloat = PhotoInfoInspectorMetrics.idealWidth) -> some View {
        FilterPanelView(
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                dismissDrawer(.filter)
                Task { @MainActor in
                    await Task.yield()
                    model.grid.showingNewSmartFolderSheet = true
                }
            },
            onClose: { dismissDrawer(.filter) },
            scopeTitle: model.grid.currentViewTitle,
            resultCount: model.grid.visiblePhotos.count,
            isSearchUpdating: model.grid.searchText != model.grid.presentedSearchText,
            isDocumentScope: model.sidebarSelection == .media(.document),
            scopedSmartFilter: model.grid.smartFolderFilter,
            onRemoveUnavailableSmartConditions: { model.removeUnavailableConditionsFromCurrentSmartFolder() },
            isSidebar: true,
            scrollMemory: filterScrollMemory,
            showAllTags: $filterShowsAllTags,
            moreFiltersExpanded: $filterMoreExpanded
        )
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(Surface.WorkspaceLayer.inspector)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Surface.WorkspaceLayer.boundary)
                .frame(width: 1)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .leading) {
            filterInspectorResizeHandle
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        // Focus and Escape belong to the inspector in every window size.
        .focusable()
        .focused($isFilterOverlayFocused)
        .focusEffectDisabled()
        .preference(key: FilterInspectorPresentedKey.self, value: true)
        .onExitCommand { dismissDrawer(.filter) }
        .onAppear {
            if filterOverlayPreviousResponder == nil {
                filterOverlayPreviousResponder = NSApp.keyWindow?.firstResponder
            }
        }
        .task {
            await Task.yield()
            guard !Task.isCancelled, showingFilter, !showingSearch else { return }
            isFilterOverlayFocused = true
        }
        .onDisappear {
            filterResizeWidth = nil
            filterResizeStartWidth = nil
            if filterResizeCursorActive {
                NSCursor.pop()
                filterResizeCursorActive = false
            }
        }
    }

    private var filterInspectorResizeHandle: some View {
        Color.clear
            .frame(width: 10)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onHover { hovering in
                guard hovering != filterResizeCursorActive else { return }
                filterResizeCursorActive = hovering
                if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        if filterResizeStartWidth == nil {
                            filterResizeStartWidth = resolvedFilterInspectorWidth
                        }
                        guard let start = filterResizeStartWidth else { return }
                        model.grid.nativeGridLayoutState.beginSidebarTransition()
                        filterResizeWidth = FilterInspectorWidthPolicy.resolved(
                            preferred: start - value.translation.width,
                            workspaceWidth: availableWorkspaceWidth,
                            sidebarWidth: showSidebar ? PhotosSidebarWidthPolicy.clamp(model.sidebarColumnWidth) : 0
                        )
                    }
                    .onEnded { _ in
                        if let width = filterResizeWidth {
                            model.settings.filterInspectorWidth = Double(width)
                        }
                        filterResizeWidth = nil
                        filterResizeStartWidth = nil
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(String(localized: "filterResizeLabel", defaultValue: "调整筛选面板宽度"))
            .accessibilityIdentifier("filterInspectorResizeHandle")
            .accessibilityValue(Text("\(Int(resolvedFilterInspectorWidth.rounded())) pt"))
            .accessibilityAdjustableAction { direction in
                let delta: CGFloat
                switch direction {
                case .increment: delta = 20
                case .decrement: delta = -20
                @unknown default: return
                }
                model.grid.nativeGridLayoutState.beginSidebarTransition()
                let width = FilterInspectorWidthPolicy.resolved(
                    preferred: resolvedFilterInspectorWidth + delta,
                    workspaceWidth: availableWorkspaceWidth,
                    sidebarWidth: showSidebar ? PhotosSidebarWidthPolicy.clamp(model.sidebarColumnWidth) : 0
                )
                model.settings.filterInspectorWidth = Double(width)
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

    var shouldUseBatchInspectorDrawer: Bool {
        libraryDrawer == .batch && mode.contentMode == .library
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
        guard shouldUseBatchInspectorDrawer else {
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
            onClose: { dismissDrawer(.batch) }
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

nonisolated enum FilterInspectorWidthPolicy {
    static func resolved(preferred: CGFloat, workspaceWidth: CGFloat, sidebarWidth: CGFloat) -> CGFloat {
        let minimum = PhotoInfoInspectorMetrics.minimumWidth
        let maximum = PhotoInfoInspectorMetrics.maximumWidth
        let requested = preferred.isFinite ? preferred : PhotoInfoInspectorMetrics.idealWidth
        guard workspaceWidth.isFinite, workspaceWidth > 0 else {
            return min(maximum, max(minimum, requested))
        }
        let available = workspaceWidth - max(0, sidebarWidth) - LayoutMetrics.mainContentMinWidthWithInspector
        return min(max(minimum, available), min(maximum, max(minimum, requested)))
    }
}

/// Preserve the collection canvas when batch details open in a compact window.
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
