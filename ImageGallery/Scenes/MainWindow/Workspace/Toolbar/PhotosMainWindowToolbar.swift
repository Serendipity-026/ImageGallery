//
//  PhotosMainWindowToolbar.swift
//  ImageGallery
//
//  Message-center button and the library toolbar mounted by
//  `PhotosMainWindowView`.
//

import SwiftUI

/// Toolbar button that opens the message center and carries its unread badge.
struct PhotosMessagesToolbarButton: View {
    let model: ContentViewModel
    @Binding var showingMessages: Bool
    @Binding var messagesAnchorX: CGFloat?

    var body: some View {
        Button { showingMessages.toggle() } label: {
            Label(String(localized: "messageCenterTitle", defaultValue: "消息"), systemImage: "bell")
                .photosToolbarSymbol()
                .toolbarCountBadge(model.importVM.sessionState.unreadReportIDs.count)
                .overlay(alignment: .topTrailing) {
                    if model.importVM.sessionState.unreadReportIDs.isEmpty,
                       model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil || model.grid.exportProgress != nil {
                        Circle().fill(statusColor).frame(width: 6, height: 6)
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
        .accessibilityValue(accessibilityStatus)
        .help(help)
        .accessibilityIdentifier("importMessagesButton")
    }

    private var statusColor: Color {
        if model.storageErrorMessage != nil { return Surface.error }
        if model.importVM.importProgress != nil || model.grid.exportProgress != nil { return Surface.activeControl }
        return model.toastQueue.first?.type.tint ?? Surface.activeControl
    }

    private var help: String {
        if let error = model.storageErrorMessage { return error }
        if let progress = model.importVM.importProgress { return progress.title }
        if let toast = model.toastQueue.first { return toast.message }
        if let report = model.importVM.sessionState.reports.first,
           model.importVM.sessionState.unreadReportIDs.contains(report.id) {
            return importMessageSummary(report)
        }
        return String(localized: "messageCenterHelp", defaultValue: "查看操作状态和导入历史")
    }

    private var accessibilityStatus: String {
        let count = model.importVM.sessionState.unreadReportIDs.count
        if count > 0 {
            let unread = String.localizedStringWithFormat(String(localized: "messageUnreadCount", defaultValue: "%lld 条未读消息"), count)
            return unread + " · " + help
        }
        if model.storageErrorMessage != nil || !model.toastQueue.isEmpty || model.importVM.importProgress != nil {
            return help
        }
        if model.grid.exportProgress != nil {
            return String(localized: "messageActiveStatus", defaultValue: "有当前操作状态")
        }
        return String(localized: "messageNoUnread", defaultValue: "没有未读消息")
    }
}

/// Import/export, view, filter, and selection actions for the library toolbar.
struct PhotosLibraryToolbar: CustomizableToolbarContent {
    let model: ContentViewModel
    let folders: [Folder]
    let tags: [Tag]
    let isFilterPresented: Bool
    let onSetFilterPresented: (Bool) -> Void
    @Binding var showingMessages: Bool
    @Binding var messagesAnchorX: CGFloat?
    let shouldUseBatchInspectorDrawer: Bool
    @Binding var photoDetailCommands: PhotoDetailCommandTokens

    var body: some CustomizableToolbarContent {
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

                // Import/export are file operations; delete and messages act
                // on items and reports. Keep a 16pt divider between the two
                // groups without shrinking any hit target.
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
            showingFilter: Binding(get: { isFilterPresented }, set: { presented in onSetFilterPresented(presented) }),
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                model.grid.showingNewSmartFolderSheet = true
                onSetFilterPresented(false)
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

    private var messagesToolbarButton: some View {
        PhotosMessagesToolbarButton(
            model: model,
            showingMessages: $showingMessages,
            messagesAnchorX: $messagesAnchorX
        )
    }
}
