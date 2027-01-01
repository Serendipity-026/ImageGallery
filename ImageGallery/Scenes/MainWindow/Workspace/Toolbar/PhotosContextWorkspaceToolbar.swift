//
//  PhotosContextWorkspaceToolbar.swift
//  ImageGallery
//
//  Context workspace toolbars for the Albums, Tags, and Duplicates overview
//  pages mounted by the main window toolbar.
//

import SwiftUI

struct PhotosContextWorkspaceToolbar: CustomizableToolbarContent {
    enum Kind {
        case tags, albums, duplicates
    }

    let kind: Kind
    let model: ContentViewModel
    let folders: [Folder]
    let workspaceToolbarState: WorkspaceToolbarState

    var body: some CustomizableToolbarContent {
        switch kind {
        case .tags: tagOverviewToolbar
        case .albums: albumOverviewToolbar
        case .duplicates: duplicateReviewToolbar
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
