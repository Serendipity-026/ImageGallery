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
            PhotosToolbarCluster { messagesToolbarButton }
        }
    }

    private var messagesToolbarButton: some View {
        Button { showingMessages.toggle() } label: {
            Label(String(localized: "messageCenterTitle", defaultValue: "消息"), systemImage: "bell")
                .photosToolbarSymbol()
                .toolbarCountBadge(model.importVM.sessionState.unreadReportIDs.count)
                .overlay(alignment: .topTrailing) {
                    if model.importVM.sessionState.unreadReportIDs.isEmpty,
                       model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil || model.grid.exportProgress != nil {
                        Circle().fill(messageStatusColor).frame(width: 6, height: 6)
                            .offset(x: 4, y: -4)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        }
        .photosToolbarButtonControl(isActive: showingMessages)
        .activeToolMark(showingMessages)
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
        .help(messageHelp)
        .accessibilityIdentifier("importMessagesButton")
    }

    private var messageStatusColor: Color {
        if model.storageErrorMessage != nil { return Surface.error }
        if model.importVM.importProgress != nil || model.grid.exportProgress != nil { return Surface.activeControl }
        return model.toastQueue.first?.type.tint ?? Surface.activeControl
    }

    private var messageHelp: String {
        if let error = model.storageErrorMessage { return error }
        if let progress = model.importVM.importProgress { return progress.title }
        if let toast = model.toastQueue.first { return toast.message }
        if let report = model.importVM.sessionState.reports.first,
           model.importVM.sessionState.unreadReportIDs.contains(report.id) {
            return importMessageSummary(report)
        }
        return String(localized: "messageCenterHelp", defaultValue: "查看操作状态和导入历史")
    }

    private var messageAccessibilityStatus: String {
        let count = model.importVM.sessionState.unreadReportIDs.count
        if count > 0 {
            let unread = String.localizedStringWithFormat(String(localized: "messageUnreadCount", defaultValue: "%lld 条未读消息"), count)
            return unread + " · " + messageHelp
        }
        if model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil {
            return messageHelp
        }
        if model.grid.exportProgress != nil {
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

    @ToolbarContentBuilder
    private var libraryToolbar: some CustomizableToolbarContent {
        // Primary actions share one system slot. Every separate ToolbarItem
        // reserves a 36pt slot even for a 28pt control, so merging related
        // actions is what actually narrows the bar; each control keeps its own
        // hit cell, hover state, help, and accessibility identifier.
        PhotosToolbarGroupItem(id: "library.primaryActions") {
            PhotosToolbarCluster {
                Button(action: { model.importVM.startImport() }) {
                    Label(Copy.Navigation.toolbarImport, systemImage: IconNames.squareAndArrowDown).photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Navigation.toolbarImport).accessibilityLabel(Copy.Navigation.toolbarImport)
                .accessibilityIdentifier("libraryToolbarImport")

                Button(action: { model.grid.batchExport() }) {
                    Label(Copy.Navigation.toolbarExport, systemImage: IconNames.squareAndArrowUp).photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .disabled(model.grid.selectedPhotosInVisible.isEmpty)
                .help(Copy.Navigation.toolbarExport).accessibilityLabel(Copy.Navigation.toolbarExport)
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

        NativePhotosToolbar(
            thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
            sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
            viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            showingFilter: Binding(get: { showingFilter }, set: { presented in
                if presented { libraryDrawer = .filter } else { dismissDrawer(.filter) }
            }),
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                model.grid.showingNewSmartFolderSheet = true
                dismissDrawer(.filter)
            },
            zoomIn: { model.grid.zoomIn() },
            zoomOut: { model.grid.zoomOut() }
        )

        // Selection actions share one slot for the same reason as the primary
        // actions: the info button and overflow menu read as one group and a
        // second native toolbar slot would add 36pt of empty chrome.
        let selected = model.grid.selectedPhotosInVisible
        PhotosToolbarGroupItem(id: "library.selectionActions") {
            NativePhotosToolbarSelectionControls(
                actions: .make(for: model) {
                    photoDetailCommands.openBatchInspector += 1
                },
                selected: selected,
                showingInfo: shouldUseBatchInspectorDrawer,
                isInDuplicatesMode: model.sidebarSelection == .duplicates,
                albums: PhotoSelectionContextPresentation.albums(
                    folders: model.grid.folders,
                    albumIDsByPhotoID: model.grid.albumIndex.albumIDsByPhotoID,
                    selected: selected
                ),
                tags: PhotoSelectionContextPresentation.tags(
                    allTags: model.grid.allTags,
                    selected: selected
                )
            )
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
                    Label(Copy.Navigation.newTag, systemImage: "plus").photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Navigation.newTag)
                .accessibilityLabel(Copy.Navigation.newTag)
                .accessibilityIdentifier("tagOverviewCreate")
            }
        }

    }

    @ToolbarContentBuilder
    private var albumOverviewToolbar: some CustomizableToolbarContent {
        let sort = Binding<AlbumSortMode>(
            get: { AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual },
            set: { model.settings.albumSortMode = $0.rawValue }
        )
        PhotosToolbarGroupItem(id: "workspace.albumActions") {
            PhotosToolbarCluster {
                Menu {
                    Picker(Copy.Navigation.sort, selection: sort) {
                        ForEach(AlbumSortMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    Label(Copy.Navigation.sort, systemImage: "arrow.up.arrow.down").photosToolbarSymbol()
                }
                .photosToolbarMenuControl(isActive: sort.wrappedValue != .manual)
                .help(Copy.Navigation.sort).accessibilityLabel(Copy.Navigation.sort)
                .accessibilityValue(sort.wrappedValue.title)
                .accessibilityIdentifier("albumOverviewSort")

                Button {
                    model.grid.beginProjectCreation()
                } label: {
                    Label(Copy.Navigation.newAlbum, systemImage: "plus").photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Navigation.newAlbum).accessibilityLabel(Copy.Navigation.newAlbum)
                .accessibilityIdentifier("albumOverviewCreate")

                Menu {
                    if sort.wrappedValue == .manual,
                       folders.count > 1 {
                        Button {
                            workspaceToolbarState.isManualOrderEditorPresented = true
                        } label: {
                            Label(Copy.Library.albumAdjustOrder, systemImage: "arrow.up.arrow.down")
                        }
                        .accessibilityIdentifier("albumOverviewAdjustOrder")
                    }
                    Button {
                        workspaceToolbarState.isFolderManagerPresented = true
                    } label: {
                        Label(Copy.Library.albumFolderManage, systemImage: "folder.badge.gearshape")
                    }
                    .accessibilityIdentifier("albumOverviewManageFolders")
                } label: {
                    Label(Copy.Accessibility.toolbarMoreLabel, systemImage: "ellipsis").photosToolbarSymbol()
                }
                .photosToolbarMenuControl()
                .help(Copy.Accessibility.toolbarMoreLabel).accessibilityLabel(Copy.Accessibility.toolbarMoreLabel)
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
                    Button(Copy.Navigation.cancel) {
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
