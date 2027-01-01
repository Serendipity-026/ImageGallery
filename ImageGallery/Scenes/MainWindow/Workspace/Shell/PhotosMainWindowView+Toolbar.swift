//
//  PhotosMainWindowView+Toolbar.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    /// Library and Viewer keep separate sidebar state so closing one never
    /// overwrites the other's preference. The native `NavigationSplitView`
    /// still animates the column through its existing onChange handlers.
    func toggleSidebar() {
        PerformanceSignposts.sidebarToggleRequested()
        if mode.contentMode == .viewer {
            isViewerSidebarPresented.toggle()
        } else {
            showSidebar.toggle()
            model.settings.showSidebar = showSidebar
        }
    }

    var searchToolbarItem: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "library.search") {
            Button {
                showingSearch.toggle()
            } label: {
                Label(Copy.Navigation.search, systemImage: "magnifyingglass").photosToolbarSymbol()
            }
            .photosToolbarButtonControl(isActive: showingSearch)
            .activeToolMark(showingSearch)
            .accessibilityAddTraits(showingSearch ? .isSelected : [])
            .help(Copy.Navigation.search).accessibilityLabel(Copy.Navigation.search)
            .accessibilityIdentifier("libraryToolbarSearchButton")

        }
    }
    var importMessagesToolbarItem: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "import.messages") {
            PhotosToolbarCluster {
                PhotosMessagesToolbarButton(
                    model: model,
                    showingMessages: $showingMessages,
                    messagesAnchorX: $messagesAnchorX
                )
            }
        }
    }

    @ToolbarContentBuilder
    private var libraryToolbar: some CustomizableToolbarContent {
        PhotosLibraryToolbar(
            model: model,
            folders: folders,
            tags: tags,
            isFilterPresented: showingFilter,
            onSetFilterPresented: { presented in
                if presented { libraryDrawer = .filter } else { dismissDrawer(.filter) }
            },
            showingMessages: $showingMessages,
            messagesAnchorX: $messagesAnchorX,
            shouldUseBatchInspectorDrawer: shouldUseBatchInspectorDrawer,
            photoDetailCommands: $photoDetailCommands
        )
    }

    @ToolbarContentBuilder
    var routedToolbar: some CustomizableToolbarContent {
        switch mode.toolbarMode {
        case .library:
            if model.sidebarSelection == .tags {
                PhotosContextWorkspaceToolbar(kind: .tags, model: model, folders: folders, workspaceToolbarState: workspaceToolbarState)
            } else if model.sidebarSelection == .albums {
                PhotosContextWorkspaceToolbar(kind: .albums, model: model, folders: folders, workspaceToolbarState: workspaceToolbarState)
            } else if model.sidebarSelection == .duplicates {
                PhotosContextWorkspaceToolbar(kind: .duplicates, model: model, folders: folders, workspaceToolbarState: workspaceToolbarState)
            } else if !usesContextWorkspaceToolbar {
                libraryToolbar
            }
        case .viewer:
            let photo = model.grid.immersivePhoto
            ViewerToolbar(
                actions: .make(
                    commandTokens: $photoDetailCommands,
                    dismiss: { photoDetailCommands.dismiss += 1 },
                    share: {
                        guard !model.grid.shouldThrottleShareRequest() else { return }
                        let urls = model.grid.shareSelectedURLs()
                        guard !urls.isEmpty else { return }
                        model.grid.sharingURLs = urls
                    },
                    rotateLeft: { model.grid.assetEditor.rotateSelected(clockwise: false) },
                    rotateRight: { model.grid.assetEditor.rotateSelected(clockwise: true) },
                    addToAlbum: addCurrentTriagePhoto(to:)
                ),
                context: ViewerToolbarContext(
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented,
                    isFilmstripVisible: isViewerFilmstripVisible,
                    mediaKind: photo.map { LibraryMediaKind.viewerKind(for: $0.fileURL) }
                ),
                isEnabled: photo != nil,
                albums: folders,
                isTriageSession: model.sidebarSelection == .unfiled,
                zoomScale: viewerZoom.scale,
                onZoomScaleChange: { newScale in
                    viewerZoom.scale = newScale
                    viewerZoom.applyScale?(newScale)
                }
            )
        case .recycleBinViewer:
            RecycleBinViewerToolbar(
                actions: RecycleBinViewerToolbarActions(
                    dismiss: { photoDetailCommands.dismiss += 1 },
                    restore: { model.grid.removalCoordinator.restoreSelectedFromTrash() },
                    requestPermanentDelete: { model.grid.removalCoordinator.requestPermanentDeleteSelected() }
                ),
                isEnabled: model.grid.immersivePhoto?.isInTrash == true
            )
        case .recycleBin:
            RecycleBinToolbar(
                selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                trashedCount: model.grid.trashedCount,
                actions: RecycleBinToolbarActions(
                    restoreSelected: { model.grid.removalCoordinator.restoreSelectedFromTrash() },
                    requestPermanentDeleteSelected: { model.grid.removalCoordinator.requestPermanentDeleteSelected() },
                    requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                )
            )
        }
    }
}
