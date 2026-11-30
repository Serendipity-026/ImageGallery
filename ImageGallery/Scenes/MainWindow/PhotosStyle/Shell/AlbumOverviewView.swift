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

private struct AlbumManualOrderSheet: View {
    let albums: [Folder]
    let onSave: ([Folder]) -> String?
    @Environment(\.dismiss) private var dismiss
    @State private var orderedAlbums: [Folder]
    @State private var saveFailureMessage: String?

    init(albums: [Folder], onSave: @escaping ([Folder]) -> String?) {
        self.albums = albums
        self.onSave = onSave
        _orderedAlbums = State(initialValue: albums)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.albumAdjustOrder)
                .font(Typography.title3.weight(.semibold))
            Text(Copy.albumAdjustOrderHint)
                .font(Typography.subheadline)
                .foregroundStyle(.secondary)
            List {
                ForEach(orderedAlbums) { album in
                    Label(album.name, systemImage: album.icon)
                }
                .onMove { source, destination in
                    orderedAlbums.move(fromOffsets: source, toOffset: destination)
                }
            }
            .frame(minWidth: 330, minHeight: 280)

            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
                Button(Copy.albumSheetSave) {
                    if let failure = onSave(orderedAlbums) {
                        saveFailureMessage = failure
                    } else {
                        dismiss()
                    }
                }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xl)
        .alert(
            Copy.albumAdjustOrder,
            isPresented: Binding(
                get: { saveFailureMessage != nil },
                set: { if !$0 { saveFailureMessage = nil } }
            )
        ) {
            Button(Copy.ok) { saveFailureMessage = nil }
        } message: {
            Text(saveFailureMessage ?? "")
        }
    }
}

private enum AlbumOverviewLayout {
    /// Reserve a common label line so mixed album-name lengths never change
    /// card height or make the grid feel uneven.
    static let titleHeight: CGFloat = 20
}

private struct AlbumFolderManagerSheet: View {
    let albums: [Folder]
    let onSave: (AlbumFolderState) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var state: AlbumFolderState
    @State private var newFolderName = ""

    init(
        initialState: AlbumFolderState,
        albums: [Folder],
        onSave: @escaping (AlbumFolderState) -> Void
    ) {
        self.albums = albums
        self.onSave = onSave
        _state = State(initialValue: initialState)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.albumFolderManagerTitle)
                .font(Typography.title3.weight(.semibold))
            Text(Copy.albumFolderManageHint)
                .font(Typography.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: Spacing.sm) {
                TextField(Copy.albumFolderName, text: $newFolderName)
                    .onSubmit(addRootFolder)
                Button(Copy.albumFolderAdd, action: addRootFolder)
                    .disabled(newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if state.folders.isEmpty {
                ContentUnavailableView(
                    Copy.albumFolderEmptyTitle,
                    systemImage: "folder",
                    description: Text(Copy.albumFolderEmptyMessage)
                )
                .frame(minHeight: 210)
            } else {
                List {
                    ForEach($state.folders) { $folder in
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            HStack(spacing: Spacing.sm) {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(.secondary)
                                TextField(Copy.albumFolderName, text: $folder.name)
                                Spacer()
                                Button(role: .destructive) {
                                    state.removeFolder(id: folder.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .help(Copy.albumFolderDeleteHint)
                                .accessibilityLabel(Copy.a11yDeleteAlbumFolder)
                            }

                            Picker(Copy.albumFolderParent, selection: $folder.parentID) {
                                Text(Copy.albumFolderTopLevel)
                                    .tag(nil as UUID?)
                                ForEach(availableParents(for: folder)) { candidate in
                                    Text(state.displayPath(for: candidate)).tag(candidate.id as UUID?)
                                }
                            }
                            .pickerStyle(.menu)
                            .controlSize(.small)
                        }
                        .padding(.vertical, Spacing.xxs)
                    }
                }
                .frame(minWidth: 460, minHeight: 280)
            }

            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                Button(Copy.albumSheetSave) {
                    state.normalize(for: albums)
                    onSave(state)
                    dismiss()
                }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xl)
    }

    private func addRootFolder() {
        state.addFolder(named: newFolderName)
        newFolderName = ""
    }

    private func availableParents(for folder: AlbumFolder) -> [AlbumFolder] {
        state.folders.filter { candidate in
            candidate.id != folder.id && !isDescendant(candidate.id, of: folder.id)
        }
    }

    private func isDescendant(_ candidateID: UUID, of ancestorID: UUID) -> Bool {
        var parentID = state.folders.first(where: { $0.id == candidateID })?.parentID
        var visited = Set<UUID>()
        while let id = parentID, visited.insert(id).inserted {
            if id == ancestorID { return true }
            parentID = state.folders.first(where: { $0.id == id })?.parentID
        }
        return false
    }
}

private struct AlbumCoverImage: View {
    /// Cover thumbnails render at one fixed pixel size. The overview card is
    /// small and square, so a dedicated size keeps the cache key stable across
    /// card reuse instead of varying with the adaptive grid column width.
    /// `CGFloat`, matching both `ThumbnailCache.bestAvailablePreview` and
    /// `ImageLoader.loadImageAsync` — as `Int` it rejected every call site.
    private static let coverPixelSize: CGFloat = 440

    let photo: Photo?
    @State private var image: NSImage?
    @State private var renderedSource: AlbumCoverImageSource?

    var body: some View {
        ZStack {
            if let displayedImage {
                Image(nsImage: displayedImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(nsColor: .controlBackgroundColor)
                Image(systemName: coverSymbol)
                    .font(Typography.sectionIcon)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .task(id: source) { await loadCover() }
        .accessibilityHidden(true)
    }

    /// Loads the cover rendition for the current source. Extracted from the
    /// view builder so the `.task` closure stays a single statement and the
    /// loading rules stay readable.
    private func loadCover() async {
        guard let photo else {
            renderedSource = nil
            image = nil
            return
        }
        let source = AlbumCoverImageSource(photo: photo)
        let kind = LibraryMediaKind.candidate(for: photo.fileURL)
        if kind == .video {
            renderedSource = source
            image = nil
            let frame = await VideoThumbnailGenerator.image(at: photo.fileURL, maxPixelSize: Self.coverPixelSize)
            guard !Task.isCancelled, renderedSource == source else { return }
            image = frame
            return
        }
        if kind != .image {
            renderedSource = source
            image = nil
            return
        }
        // A card may retain its view state while its cover changes. Show
        // only a rendition that belongs to the incoming cover, never the
        // prior album's image while the next decode is still in flight.
        let preview = ThumbnailCache.shared.bestAvailablePreview(
            url: photo.fileURL,
            targetPixelSize: Self.coverPixelSize
        )
        renderedSource = source
        image = preview
        let loaded = await ImageLoader.loadImageAsync(at: photo.fileURL, maxPixelSize: Self.coverPixelSize)
        guard !Task.isCancelled, renderedSource == source else { return }
        image = loaded
    }

    private var coverSymbol: String {
        guard let photo else { return "photo.on.rectangle.angled" }
        switch LibraryMediaKind.candidate(for: photo.fileURL) {
        case .video: return "film"
        case .audio: return "waveform"
        case .document: return "doc.text"
        default: return "photo.on.rectangle.angled"
        }
    }

    private var displayedImage: NSImage? {
        guard let photo, let source else { return nil }
        if renderedSource == source {
            return image
        }
        // The body can update one pass before the replacement task starts.
        // A matching cache entry is safe to show synchronously; otherwise the
        // neutral placeholder keeps the card's subject truthful.
        return ThumbnailCache.shared.bestAvailablePreview(
            url: photo.fileURL,
            targetPixelSize: Self.coverPixelSize
        )
    }

    private var source: AlbumCoverImageSource? {
        photo.map(AlbumCoverImageSource.init)
    }
}

/// A cover record can keep its database identity while a missing file is
/// re-linked. The rendering identity must therefore include the source URL,
/// not only the record ID.
private struct AlbumCoverImageSource: Equatable {
    let photoID: UUID
    let fileURL: URL

    init(photo: Photo) {
        photoID = photo.id
        fileURL = photo.fileURL
    }
}
