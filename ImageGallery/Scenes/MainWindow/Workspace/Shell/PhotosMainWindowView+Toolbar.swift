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
                Label(Copy.search, systemImage: "magnifyingglass").photosToolbarSymbol()
            }
            .photosToolbarButtonControl(isActive: showingSearch).photosToolbarClusterControl()
            .accessibilityAddTraits(showingSearch ? .isSelected : [])
            .help(Copy.search).accessibilityLabel(Copy.search)
            .accessibilityIdentifier("libraryToolbarSearchButton")

        }
    }
    var importMessagesToolbarItem: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "import.messages") {
            PhotosToolbarCluster { messagesToolbarButton }
        }
    }

    private var messagesToolbarButton: some View {
        Button { showingMessages.toggle() } label: {
            Label(String(localized: "messageCenterTitle", defaultValue: "消息"), systemImage: "bell")
                .photosToolbarSymbol()
                .overlay(alignment: .topTrailing) {
                    let count = model.importVM.sessionState.unreadReportIDs.count
                    if count > 0 {
                        Text(count > 99 ? "99+" : "\(count)")
                            .font(Typography.caption2.weight(.bold))
                            .foregroundStyle(Surface.inkOnAccent)
                            .padding(.horizontal, Spacing.xs).padding(.vertical, Spacing.xxs)
                            .background(Surface.destructive, in: Capsule())
                            .offset(x: 8, y: -7)
                    } else if model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil || model.grid.exportProgress != nil {
                        Circle().fill(Surface.destructive).frame(width: 6, height: 6)
                            .offset(x: 4, y: -4)
                    }
                }
        }
        .photosToolbarButtonControl(isActive: showingMessages)
        .photosToolbarClusterControl()
        .accessibilityAddTraits(showingMessages ? .isSelected : [])
        .background {
            ToolbarPopoverAnchor { x in
                if messagesAnchorX.map({ abs($0 - x) > 0.5 }) ?? true {
                    messagesAnchorX = x
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityLabel(String(localized: "messageCenterTitle", defaultValue: "消息"))
        .accessibilityValue(messageAccessibilityStatus)
        .help(String(localized: "messageCenterHelp", defaultValue: "查看操作状态和导入历史"))
        .accessibilityIdentifier("importMessagesButton")
    }

    private var messageAccessibilityStatus: String {
        let count = model.importVM.sessionState.unreadReportIDs.count
        if count > 0 {
            return String.localizedStringWithFormat(String(localized: "messageUnreadCount", defaultValue: "%lld 条未读消息"), count)
        }
        if model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil || model.grid.exportProgress != nil {
            return String(localized: "messageActiveStatus", defaultValue: "有当前操作状态")
        }
        return String(localized: "messageNoUnread", defaultValue: "没有未读消息")
    }

    /// The inspector belongs to the same task surface as the selection it
    /// describes. Keeping it in-window avoids the detached utility panel and
    /// makes the grid remain available while a batch edit is in progress.

    @ToolbarContentBuilder
    var routedToolbar: some CustomizableToolbarContent {
        switch mode.toolbarMode {
        case .library:
            if model.sidebarSelection == .tags {
                tagOverviewToolbar
            } else if model.sidebarSelection == .albums {
                albumOverviewToolbar
            } else if model.sidebarSelection == .duplicates {
                duplicateReviewToolbar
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
                    rotateLeft: { model.grid.rotateSelected(clockwise: false) },
                    rotateRight: { model.grid.rotateSelected(clockwise: true) },
                    addToAlbum: addCurrentTriagePhoto(to:)
                ),
                context: ViewerToolbarContext(
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented,
                    isFilmstripVisible: isViewerFilmstripVisible,
                    isDocument: photo.map { (LibraryMediaKind.candidate(for: $0.fileURL) ?? .image) != .image } ?? false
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

                // 导入/导出是文件操作，删除/通知是对象与消息操作：
                // 在两组之间留一条 16pt 分隔线，不缩小任何命中格。
                Divider()
                    .frame(height: 16)
                    .padding(.horizontal, Spacing.xs)
                    .accessibilityHidden(true)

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

    @ToolbarContentBuilder
    private var tagOverviewToolbar: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "workspace.tagActions") {
            PhotosToolbarCluster {
                Button {
                    model.grid.newTagName = ""
                    model.grid.showingNewTagAlert = true
                } label: {
                    Label(Copy.newTag, systemImage: "plus").photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.newTag)
                .accessibilityLabel(Copy.newTag)
                .accessibilityIdentifier("tagOverviewCreate")
            }
        }

    }

    @ToolbarContentBuilder
    private var albumOverviewToolbar: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "workspace.albumActions") {
            PhotosToolbarCluster {
                Menu {
                    ForEach(AlbumSortMode.allCases) { mode in
                        Button {
                            model.settings.albumSortMode = mode.rawValue
                        } label: {
                            if (AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual) == mode {
                                Label(mode.title, systemImage: "checkmark")
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                } label: {
                    Label(Copy.sort, systemImage: "arrow.up.arrow.down").photosToolbarSymbol()
                }
                .photosToolbarMenuControl(isActive: (AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual) != .manual)
                .photosToolbarClusterControl()
                .help(Copy.sort).accessibilityLabel(Copy.sort)
                .accessibilityValue((AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual).title)
                .accessibilityIdentifier("albumOverviewSort")

                Button {
                    model.grid.newFolderName = ""
                    model.grid.newFolderParentID = nil
                    model.grid.showingNewFolderAlert = true
                } label: {
                    Label(Copy.newAlbum, systemImage: "plus").photosToolbarSymbol()
                }
                .photosToolbarButtonControl().photosToolbarClusterControl()
                .help(Copy.newAlbum).accessibilityLabel(Copy.newAlbum)
                .accessibilityIdentifier("albumOverviewCreate")

                Menu {
                    if (AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual) == .manual,
                       folders.count > 1 {
                        Button {
                            workspaceToolbarState.isManualOrderEditorPresented = true
                        } label: {
                            Label(Copy.albumAdjustOrder, systemImage: "arrow.up.arrow.down")
                        }
                        .accessibilityIdentifier("albumOverviewAdjustOrder")
                    }
                    Button {
                        workspaceToolbarState.isFolderManagerPresented = true
                    } label: {
                        Label(Copy.albumFolderManage, systemImage: "folder.badge.gearshape")
                    }
                    .accessibilityIdentifier("albumOverviewManageFolders")
                } label: {
                    Label(Copy.toolbarMoreLabel, systemImage: "ellipsis").photosToolbarSymbol()
                }
                .photosToolbarMenuControl().photosToolbarClusterControl()
                .help(Copy.toolbarMoreLabel).accessibilityLabel(Copy.toolbarMoreLabel)
                .accessibilityIdentifier("albumOverviewMoreActions")
            }
        }
    }

    @ToolbarContentBuilder
    private var duplicateReviewToolbar: some CustomizableToolbarContent {
        let groups = model.grid.duplicateGroups
        if !groups.isEmpty {
            ToolbarItem(id: "workspace.duplicates", placement: .primaryAction) {
                if model.grid.duplicateCleanupInFlight {
                    Button(Copy.cancel) {
                        workspaceToolbarState.duplicateCleanupTask?.cancel()
                    }
                    .photosToolbarTextControl()
                    .accessibilityIdentifier("duplicateReviewCleanButton")
                } else {
                    Button(String(localized: "duplicateKeepSelectedAction", defaultValue: "保留所选，移除其余…")) {
                        workspaceToolbarState.showingDuplicateConfirmation = true
                    }
                    .photosToolbarTextControl()
                    .disabled(workspaceToolbarState.duplicateKeepers.count != groups.count)
                    .accessibilityIdentifier("duplicateReviewCleanButton")
                }
            }
        }
    }
}
