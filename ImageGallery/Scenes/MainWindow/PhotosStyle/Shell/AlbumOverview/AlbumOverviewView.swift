//
//  AlbumOverviewView.swift
//  ImageGallery
//

import AppKit
import SwiftUI
import SwiftData
import os

/// A calm, native-feeling landing page for the Albums sidebar item. It keeps
/// cover selection and ordering discoverable without making them permanent
/// toolbar noise in the main photo browser.
struct AlbumOverviewView: View {
    let albums: [Folder]
    let photosByID: [UUID: Photo]
    let photoIDsByAlbumID: [UUID: Set<UUID>]
    @Bindable var settings: UserSettings
    let onOpenAlbum: (UUID) -> Void
    let onCreateAlbum: () -> Void
    let onRenameAlbum: (Folder) -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var isManualOrderEditorPresented = false
    @State private var isFolderManagerPresented = false
    @State private var searchText = ""
    @State private var isSearchFocused = false
    @State private var isSearchExpanded = false

    private var sortMode: AlbumSortMode {
        AlbumSortMode(rawValue: settings.albumSortMode) ?? .manual
    }

    private var pinnedIDs: Set<UUID> {
        Set(settings.albumPinnedIDs.compactMap(UUID.init(uuidString:)))
    }

    private var orderedAlbums: [Folder] {
        AlbumPresentationPolicy.ordered(albums, mode: sortMode, pinnedIDs: pinnedIDs)
    }

    private var matchingAlbums: [Folder] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return orderedAlbums }
        return orderedAlbums.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var folderState: AlbumFolderState {
        var state = AlbumFolderState(data: settings.albumFolderStateData)
        state.normalize(for: albums)
        return state
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CollectionOverviewLayout.sectionSpacing) {
                if matchingAlbums.isEmpty {
                    EmptyStateView(
                        icon: "rectangle.stack",
                        title: orderedAlbums.isEmpty
                            ? Copy.albumOverviewEmptyTitle
                            : Copy.emptyNoMatchSearch,
                        subtitle: orderedAlbums.isEmpty
                            ? Copy.albumOverviewEmptyMessage
                            : Copy.hintSearchOther,
                        style: .neutral,
                        primaryAction: orderedAlbums.isEmpty
                            ? .init(label: Copy.newAlbum, systemImage: "plus", onTap: onCreateAlbum)
                            : nil,
                        useNativeStyle: true
                    )
                    .frame(
                        maxWidth: .infinity,
                        minHeight: CollectionOverviewLayout.emptyStateMinimumHeight
                    )
                    .accessibilityIdentifier("albumOverviewEmpty")
                } else if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    albumFolderContent
                } else {
                    albumGrid(matchingAlbums)
                }
            }
            .padding(CollectionOverviewLayout.contentInset)
        }
        .accessibilityIdentifier("albumOverview")
        .toolbar {
            overviewToolbar
        }
        .sheet(isPresented: $isManualOrderEditorPresented) {
            AlbumManualOrderSheet(
                albums: orderedAlbums,
                onSave: saveManualOrder
            )
        }
        .sheet(isPresented: $isFolderManagerPresented) {
            AlbumFolderManagerSheet(
                initialState: folderState,
                albums: albums,
                onSave: { state in
                    settings.albumFolderStateData = state.encodedData()
                }
            )
        }
    }

    @ViewBuilder
    private var albumFolderContent: some View {
        if folderState.folders.isEmpty {
            albumGrid(orderedAlbums)
        } else {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                albumGrid(orderedAlbums.filter { folderState.albumFolderID(for: $0.id) == nil })
                ForEach(folderState.folders(in: nil)) { folder in
                    albumFolderSection(folder, depth: 0)
                }
            }
        }
    }

    private func albumFolderSection(_ folder: AlbumFolder, depth: Int) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: Spacing.md) {
            Label(folder.name, systemImage: "folder.fill")
                .font(Typography.title3.weight(.semibold))
                .padding(.leading, CGFloat(depth) * Spacing.lg)

            albumGrid(
                orderedAlbums.filter { folderState.albumFolderID(for: $0.id) == folder.id },
                leadingInset: CGFloat(depth) * Spacing.lg
            )

            ForEach(folderState.folders(in: folder.id)) { child in
                albumFolderSection(child, depth: depth + 1)
            }
        })
    }

    @ViewBuilder
    private func albumGrid(_ albums: [Folder], leadingInset: CGFloat = 0) -> some View {
        if !albums.isEmpty {
            LazyVGrid(
                columns: [GridItem(
                    .adaptive(
                        minimum: CollectionOverviewCardLayout.minimumWidth,
                        maximum: CollectionOverviewCardLayout.maximumWidth
                    ),
                    spacing: CollectionOverviewCardLayout.spacing
                )],
                spacing: CollectionOverviewCardLayout.spacing
            ) {
                ForEach(albums) { album in
                    albumCard(album)
                }
            }
            .padding(.leading, leadingInset)
        }
    }

    private func albumCard(_ album: Folder) -> some View {
        let isPinned = pinnedIDs.contains(album.id)
        return Button {
            onOpenAlbum(album.id)
        } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        AlbumCoverImage(photo: resolvedCover(for: album))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if isPinned {
                            Image(systemName: "pin.fill")
                                .font(Typography.caption.weight(.semibold))
                                .padding(Spacing.xsPlus)
                                .photoThumbnailBadgeSurface(Circle())
                                .padding(Spacing.xsPlus)
                        }
                    }

                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Text(album.name)
                        .font(Typography.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .layoutPriority(1)

                    Text(photoIDsByAlbumID[album.id]?.count ?? 0, format: .number)
                        .font(Typography.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                    .frame(
                        maxWidth: .infinity,
                        minHeight: AlbumOverviewLayout.titleHeight,
                        maxHeight: AlbumOverviewLayout.titleHeight,
                        alignment: .leading
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                onRenameAlbum(album)
            } label: {
                Label(Copy.renameAlbum, systemImage: "pencil")
            }

            Button {
                togglePinned(album.id)
            } label: {
                Label(
                    isPinned
                        ? Copy.albumUnpin
                        : Copy.albumPin,
                    systemImage: isPinned ? "pin.slash" : "pin"
                )
            }
            Menu {
                Button(Copy.albumFolderNone) {
                    updateFolderState { $0.assign(albumID: album.id, to: nil) }
                }
                Divider()
                ForEach(folderState.flattenedFolders()) { folder in
                    Button(folderState.displayPath(for: folder)) {
                        updateFolderState { $0.assign(albumID: album.id, to: folder.id) }
                    }
                }
            } label: {
                Label(Copy.albumMoveToFolder, systemImage: "folder")
            }
            if settings.albumCoverPhotoIDs[album.id.uuidString] != nil {
                Button {
                    settings.albumCoverPhotoIDs.removeValue(forKey: album.id.uuidString)
                } label: {
                    Label(Copy.albumResetCover, systemImage: "arrow.counterclockwise")
                }
            }
        }
        .accessibilityIdentifier("albumCard-\(album.id.uuidString)")
    }

    private func resolvedCover(for album: Folder) -> Photo? {
        if let rawID = settings.albumCoverPhotoIDs[album.id.uuidString],
           let id = UUID(uuidString: rawID),
           let cover = photosByID[id],
           photoIDsByAlbumID[album.id]?.contains(id) == true,
           !cover.isInTrash {
            return cover
        }
        return photoIDsByAlbumID[album.id]?
            .compactMap { photosByID[$0] }
            .filter { !$0.isInTrash }
            .max { $0.importedAt < $1.importedAt }
    }

    private func togglePinned(_ id: UUID) {
        var ids = pinnedIDs
        if !ids.insert(id).inserted { ids.remove(id) }
        settings.albumPinnedIDs = ids.map(\.uuidString).sorted()
    }

    /// Persists manual album ordering as one all-or-nothing interaction. The
    /// sheet remains open on failure so a user can retry rather than seeing a
    /// briefly reordered grid that silently returns after the next refresh.
    private func saveManualOrder(_ albums: [Folder]) -> String? {
        let previousOrders = Dictionary(uniqueKeysWithValues: albums.map { ($0.id, $0.order) })
        for (index, album) in albums.enumerated() {
            album.order = index
        }
        do {
            try modelContext.save()
            return nil
        } catch {
            for album in albums {
                album.order = previousOrders[album.id] ?? album.order
            }
            Logger.swiftData.error(
                "Album order save failed: \(error.localizedDescription, privacy: .private)"
            )
            return Copy.folderOperationFailed(.reorder, error.localizedDescription)
        }
    }

    private func updateFolderState(_ update: (inout AlbumFolderState) -> Void) {
        var state = folderState
        update(&state)
        state.normalize(for: albums)
        settings.albumFolderStateData = state.encodedData()
    }

    /// Keep collection actions together and place search at the trailing edge.
    @ToolbarContentBuilder
    private var overviewToolbar: some ToolbarContent {
        let prompt = Copy.albumOverviewSearch
        PhotosToolbarGroupItem(id: "workspace.albumActions") {
            PhotosToolbarCluster {
                sortMenu
                createAlbumButton
                managementMenu
            }
        }
        PhotosToolbarGroupItem(id: "workspace.albumSearch") {
            ExpandableToolbarSearch(
                text: $searchText,
                isFocused: $isSearchFocused,
                isExpanded: $isSearchExpanded,
                onSubmit: {},
                prompt: prompt,
                identifier: "albumOverviewSearch",
                accessibilityLabel: prompt,
                accessibilityHelp: prompt
            )
        }
    }

    private var sortMenu: some View {
        Menu {
            ForEach(AlbumSortMode.allCases) { mode in
                Button {
                    settings.albumSortMode = mode.rawValue
                } label: {
                    if sortMode == mode {
                        Label(mode.title, systemImage: "checkmark")
                    } else {
                        Text(mode.title)
                    }
                }
            }
        } label: {
            Label(Copy.sort, systemImage: "arrow.up.arrow.down")
                .photosToolbarSymbol()
        }
        .photosToolbarMenuControl()
        .photosToolbarClusterControl()
        .help(Copy.sort)
        .accessibilityLabel(Copy.sort)
        .accessibilityValue(sortMode.title)
        .accessibilityIdentifier("albumOverviewSort")
    }

    private var createAlbumButton: some View {
        Button(action: onCreateAlbum) {
            Label(Copy.newAlbum, systemImage: "plus")
                .photosToolbarSymbol()
        }
        .photosToolbarButtonControl()
        .photosToolbarClusterControl()
        .help(Copy.newAlbum)
        .accessibilityLabel(Copy.newAlbum)
        .accessibilityIdentifier("albumOverviewCreate")
    }

    private var managementMenu: some View {
        Menu {
            managementMenuItems
        } label: {
            Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
                .photosToolbarSymbol()
        }
        .photosToolbarMenuControl()
        .photosToolbarClusterControl()
        .help(Copy.toolbarMoreLabel)
        .accessibilityLabel(Copy.toolbarMoreLabel)
        .accessibilityIdentifier("albumOverviewMoreActions")
    }

    @ViewBuilder
    private var managementMenuItems: some View {
        if sortMode == .manual, orderedAlbums.count > 1 {
            Button {
                isManualOrderEditorPresented = true
            } label: {
                Label(Copy.albumAdjustOrder, systemImage: "arrow.up.arrow.down")
            }
            .accessibilityIdentifier("albumOverviewAdjustOrder")
        }

        Button {
            isFolderManagerPresented = true
        } label: {
            Label(Copy.albumFolderManage, systemImage: "folder.badge.gearshape")
        }
        .accessibilityIdentifier("albumOverviewManageFolders")
    }
}
