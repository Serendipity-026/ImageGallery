//
//  PhotosMainWindowView+Toolbar.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    func toggleSidebar() {
        PerformanceSignposts.sidebarToggleRequested()
        if mode.contentMode == .viewer {
            isViewerSidebarPresented.toggle()
        } else {
            showSidebar.toggle()
            model.settings.showSidebar = showSidebar
        }
    }

    var importMessagesToolbarItem: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "import.messages") {
            PhotosToolbarCluster { messagesToolbarButton }
        }
    }

    private var messagesToolbarButton: some View {
        Button { showingMessages.toggle() } label: {
            Label("消息", systemImage: "bell")
                .photosToolbarSymbol()
                .overlay(alignment: .topTrailing) {
                    let count = model.importVM.sessionState.unreadReportIDs.count
                    if count > 0 {
                        Text(count > 99 ? "99+" : "\(count)")
                            .font(Typography.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4).padding(.vertical, 2)
                            .background(.red, in: Capsule())
                            .offset(x: 8, y: -7)
                    }
                }
        }
        .photosToolbarButtonControl()
        .photosToolbarClusterControl()
        .accessibilityLabel("消息")
        .help("导入消息")
        .accessibilityIdentifier("importMessagesButton")
        .popover(isPresented: $showingMessages) { importMessages }
    }

    /// The inspector belongs to the same task surface as the selection it
    /// describes. Keeping it in-window avoids the detached utility panel and
    /// makes the grid remain available while a batch edit is in progress.

    @ToolbarContentBuilder
    var routedToolbar: some CustomizableToolbarContent {
        switch mode.toolbarMode {
        case .library:
            if !usesContextWorkspaceToolbar {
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
                    rotateLeft: { model.grid.rotateSelected(clockwise: false) },
                    rotateRight: { model.grid.rotateSelected(clockwise: true) },
                    addToAlbum: addCurrentTriagePhoto(to:)
                ),
                context: ViewerToolbarContext(
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented,
                    isFilmstripVisible: isViewerFilmstripVisible,
                    isDocument: photo.flatMap { LibraryMediaKind.candidate(for: $0.fileURL) } == .document
                ),
                isEnabled: photo != nil,
                albums: folders,
                isTriageSession: model.sidebarSelection == .unfiled
            )
        case .recycleBinViewer:
            RecycleBinViewerToolbar(
                actions: RecycleBinViewerToolbarActions(
                    dismiss: { photoDetailCommands.dismiss += 1 },
                    restore: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDelete: { model.grid.requestPermanentDeleteSelected() }
                ),
                isEnabled: model.grid.immersivePhoto?.isInTrash == true
            )
        case .recycleBin:
            RecycleBinToolbar(
                selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                trashedCount: model.grid.trashedCount,
                actions: RecycleBinToolbarActions(
                    restoreSelected: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDeleteSelected: { model.grid.requestPermanentDeleteSelected() },
                    requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                )
            )
        }
    }

    /// Album, tag, and duplicate-review destinations own their search and
    /// actions in their own toolbar items. Leaving the photo-browser toolbar
    /// in place there created two searches with different scopes and exposed
    /// filters, view modes, and sorting that did not describe the page.

    @ToolbarContentBuilder
    private var libraryToolbar: some CustomizableToolbarContent {
        // Primary actions share one system slot. Every separate ToolbarItem
        // reserves a 36pt slot even for a 28pt control, so merging related
        // actions is what actually narrows the bar; each control keeps its own
        // hit cell, hover state, help, and accessibility identifier.
        PhotosToolbarGroupItem(id: "library.primaryActions") {
            PhotosToolbarCluster {
                Button(action: { model.importVM.startImport() }) {
                    Label(Copy.toolbarImport, systemImage: IconNames.squareAndArrowDown).photosToolbarSymbol()
                }
                .photosToolbarButtonControl().photosToolbarClusterControl()
                .help(Copy.toolbarImport).accessibilityLabel(Copy.toolbarImport)
                .accessibilityIdentifier("libraryToolbarImport")

                Button(action: { model.grid.batchExport() }) {
                    Label(Copy.toolbarExport, systemImage: IconNames.squareAndArrowUp).photosToolbarSymbol()
                }
                .photosToolbarButtonControl().photosToolbarClusterControl()
                .disabled(model.grid.selectedPhotosInVisible.isEmpty)
                .help(Copy.toolbarExport).accessibilityLabel(Copy.toolbarExport)
                .accessibilityIdentifier("libraryToolbarExport")

                PhotosToolbarDeleteAction(
                    hasSelection: !model.grid.selectedPhotosInVisible.isEmpty,
                    onDelete: { model.grid.handleDelete() }
                )

                messagesToolbarButton
            }
        }

        LibraryToolbar(
            thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
            sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
            viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            showingFilter: $showingFilter,
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                model.grid.showingNewSmartFolderSheet = true
                showingFilter = false
            },
            zoomIn: { model.grid.zoomIn() },
            zoomOut: { model.grid.zoomOut() }
        )

        // Selection actions share one slot for the same reason as the primary
        // actions: the info button and overflow menu read as one group and a
        // second native toolbar slot would add 36pt of empty chrome.
        let selectedCount = model.grid.selectedPhotosInVisible.count
        PhotosToolbarGroupItem(id: "library.selectionActions") {
            PhotosToolbarCluster {
                NativePhotosToolbarSelectionControls(
                    control: .info,
                    actions: .make(for: model) {
                        photoDetailCommands.openBatchInspector += 1
                    },
                    selectedCount: selectedCount,
                    isInDuplicatesMode: model.sidebarSelection == .duplicates,
                    albums: PhotoSelectionContextPresentation.albums(
                        folders: model.grid.folders,
                        albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                        selected: model.grid.selectedPhotosInVisible
                    ),
                    tags: PhotoSelectionContextPresentation.tags(
                        allTags: model.grid.allTags,
                        selected: model.grid.selectedPhotosInVisible
                    )
                )
                NativePhotosToolbarSelectionControls(
                    control: .more,
                    actions: .make(for: model) {
                        photoDetailCommands.openBatchInspector += 1
                    },
                    selectedCount: selectedCount,
                    isInDuplicatesMode: model.sidebarSelection == .duplicates,
                    albums: PhotoSelectionContextPresentation.albums(
                        folders: model.grid.folders,
                        albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                        selected: model.grid.selectedPhotosInVisible
                    ),
                    tags: PhotoSelectionContextPresentation.tags(
                        allTags: model.grid.allTags,
                        selected: model.grid.selectedPhotosInVisible
                    )
                )
            }
        }
    }
}
