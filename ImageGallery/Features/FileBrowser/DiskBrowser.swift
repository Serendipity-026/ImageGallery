import QuickLook
import SwiftUI

struct DiskBrowser: View {
    let root: DiskFolder
    let path: [String]
    @Bindable var model: ContentViewModel
    @Binding var showingSearch: Bool
    @State private var query = ""
    let select: (SidebarSelection) -> Void
    @State private var access: DirectoryAccess?
    private var directory: URL? { access?.directory(path) }
    @State private var listing: DiskListing?
    @State private var results = DiskResults()
    private var items: [DiskItem] { results.items }
    @State private var selection: URL?
    @State private var preview: URL?
    private var enclosingFolder: SidebarSelection? {
        if !path.isEmpty { return .diskFolder(root.id, Array(path.dropLast())) }
        guard !root.isVolume else { return nil }
        let folders = DiskFolders.shared
        let hierarchy = DiskHierarchy(volumes: folders.sources, grants: folders.roots)
        guard let node = hierarchy.node(at: root.path), node.depth > 0 else { return nil }
        return hierarchy.node(at: node.url.deletingLastPathComponent().path)?.id
    }

    private var grid: Bool { model.viewMode == .grid }
    private var tileWidth: CGFloat { model.grid.thumbnailSize }
    @State private var viewing: URL?
    @FocusState private var searchFocused: Bool
    @FocusState private var gridFocused: Bool
    @State private var failure: String?
    @State private var loading = true
    @State private var revision = 0
    @State private var monitor: DiskDirectoryWatch?
    @State private var changeTask: Task<Void, Never>?

    private struct DisplayRequest: Equatable {
        let listingID: UUID?
        let sort: SortOption
        let filter: FilterState
        let query: String
    }

    private var displayRequest: DisplayRequest {
        DisplayRequest(
            listingID: listing?.id, sort: model.grid.sortOption,
            filter: model.filterState, query: query)
    }

    private func stopWatching() {
        changeTask?.cancel()
        changeTask = nil
        if let monitor { Task { await monitor.stop() } }
        monitor = nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if let failure {
                ContentUnavailableView {
                    Label(Copy.Library.diskBrowserUnreadableFolder, systemImage: "folder.badge.questionmark")
                } description: {
                    Text(failure)
                } actions: {
                    Button(Copy.Feedback.storageRetry) { revision += 1 }
                    Button(Copy.Library.diskBrowserReselectFolder) {
                        DiskFolders.shared.choose(replacing: root.isVolume ? nil : root.id, at: directory) {
                            select(.diskFolder($0))
                        }
                    }
                }
            } else if loading && items.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if items.isEmpty {
                if !query.isEmpty || model.filterState.isActive {
                    ContentUnavailableView {
                        Label(Copy.Library.diskBrowserNoMatchingFiles, systemImage: "magnifyingglass")
                    } actions: {
                        Button(Copy.Library.diskBrowserClearSearchAndFilters) {
                            query = ""
                            model.filterState = FilterState()
                        }
                    }
                } else {
                    ContentUnavailableView(Copy.Library.diskBrowserEmptyFolder, systemImage: "folder")
                }
            } else {
                ScrollViewReader { reader in
                    Group {
                        if grid { fileGrid(reader) } else { fileList }
                    }
                    .onChange(of: grid) { _, _ in
                        if let selection { reader.scrollTo(selection, anchor: .center) }
                    }
                    .onChange(of: viewing) { previous, active in
                        if active == nil, let previous, selection == previous {
                            reader.scrollTo(previous)
                            gridFocused = grid
                        }
                    }
                    .quickLookPreview($preview, in: results.files)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .disabled(viewing != nil)
        .accessibilityHidden(viewing != nil)
        .overlay {
            if let index = results.fileIndex(for: viewing), let item = results.item(for: viewing) {
                DiskAssetViewer(item: item, index: index, count: results.files.count) { offset in
                    if let next = results.adjacent(to: viewing, offset: offset) {
                        viewing = next
                    }
                } close: {
                    selection = viewing
                    viewing = nil
                }
            }
        }
        .background {
            if viewing == nil && !showingSearch {
                Group {
                    Button(Copy.Library.diskBrowserEnclosingFolder) {
                        if let enclosingFolder { select(enclosingFolder) }
                    }
                    .disabled(enclosingFolder == nil).keyboardShortcut(.upArrow, modifiers: .command)
                    Button(Copy.Library.diskBrowserQuickLook) { preview = selection }
                        .disabled(results.fileIndex(for: selection) == nil)
                        .keyboardShortcut(.space, modifiers: [])
                    Button(Copy.Library.diskBrowserRefresh) { revision += 1 }.keyboardShortcut("r")
                }
                .frame(width: 0, height: 0).clipped().opacity(0).accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            if showingSearch {
                TextField(Copy.Library.diskBrowserSearchPlaceholder, text: $query)
                    .accessibilityIdentifier("diskSearchField")
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                    .focused($searchFocused)
                    .onAppear { searchFocused = true }
                    .onSubmit { showingSearch = false }
                    .onExitCommand {
                        query = ""
                        showingSearch = false
                    }
                    .padding(Spacing.sm)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.md))
                    .padding(Spacing.md)
            }
        }
        .onChange(of: searchFocused) { _, focused in
            if !focused { showingSearch = false }
        }
        .onChange(of: viewing) { _, value in model.diskViewerURL = value }
        .task(id: displayRequest) { await updateResults(displayRequest) }
        .task(id: revision) { await readDirectory() }
        .onDisappear {
            stopWatching()
            preview = nil
            access = nil
            if model.diskViewerURL == viewing { model.diskViewerURL = nil }
        }
    }

    private var fileList: some View {
        List(items, selection: $selection) { item in
            HStack(spacing: Spacing.md) {
                DiskThumbnail(item: item, compact: true).frame(width: 28, height: 28)
                Text(verbatim: item.name).lineLimit(1).truncationMode(.middle)
                Spacer()
                if let date = item.modified {
                    Text(date, format: .dateTime.year().month().day().hour().minute())
                        .foregroundStyle(Surface.textSecondary).lineLimit(1).fixedSize()
                }
                Group {
                    if let size = item.size {
                        Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                    } else if item.directory {
                        Image(systemName: "chevron.right")
                    }
                }.foregroundStyle(Surface.textSecondary).frame(width: 90, alignment: .trailing)
            }
            .frame(height: 36).contentShape(Rectangle())
            .accessibilityIdentifier("diskItem-" + item.name)
            .contextMenu { menu(item) }
            .tag(item.id)
        }
        .listStyle(.inset)
        .environment(\.defaultMinListRowHeight, 44)
        .transaction { $0.disablesAnimations = true }
        .contextMenu(forSelectionType: URL.self) { _ in
        } primaryAction: { ids in
            if let item = results.item(for: ids.first) { open(item) }
        }
        .onKeyPress(.return) {
            guard let item = results.item(for: selection) else { return .ignored }
            open(item)
            return .handled
        }
    }

    @ViewBuilder private func menu(_ item: DiskItem) -> some View {
        Button(item.directory ? Copy.Library.diskBrowserOpenFolder : Copy.Library.diskBrowserOpenFile) { open(item) }
        if !item.directory {
            Button(Copy.Library.diskBrowserQuickLook) {
                selection = item.url
                preview = item.url
            }
        }
        Button(Copy.Navigation.revealInFinder) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
    }

    private func fileGrid(_ reader: ScrollViewProxy) -> some View {
        GeometryReader { geometry in
            let columns = max(1, Int((geometry.size.width - 20) / (tileWidth + 16)))
            ScrollView {
                gridContent(columns: columns)
            }
            .focusable().focusEffectDisabled().focused($gridFocused)
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .return]) { key in
                handleGridKey(key, columns: columns, reader: reader)
            }
        }
    }

    private func gridContent(columns: Int) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.lg), count: columns), spacing: 18
        ) {
            ForEach(items) { item in
                gridTile(item)
            }
        }.padding(18)
    }

    private func gridTile(_ item: DiskItem) -> some View {
        DiskTile(item: item, selected: selection == item.id, height: tileWidth * 0.76)
            .id(item.id)
            .onTapGesture(count: 2) { open(item) }
            .onTapGesture {
                selection = item.id
                gridFocused = true
            }
            .accessibilityAction { open(item) }
            .contextMenu { menu(item) }
    }

    private func handleGridKey(_ key: KeyPress, columns: Int, reader: ScrollViewProxy) -> KeyPress.Result {
        guard viewing == nil, !items.isEmpty, key.modifiers.isDisjoint(with: [.command, .option]) else {
            return .ignored
        }
        let current = results.row(for: selection)
        if key.key == .return {
            if let current { open(items[current]) }
            return .handled
        }
        let delta: Int
        switch key.key {
        case .leftArrow: delta = -1
        case .rightArrow: delta = 1
        case .upArrow: delta = -columns
        default: delta = columns
        }
        let next = current.map { min(items.count - 1, max(0, $0 + delta)) } ?? 0
        selection = items[next].id
        reader.scrollTo(items[next].id)
        return .handled
    }

    private func open(_ item: DiskItem) {
        if item.directory {
            if let grant = DiskFolders.shared.roots.first(where: { $0.path == item.url.path }) {
                select(.diskFolder(grant.id))
            } else {
                select(.diskFolder(root.id, path + [item.name]))
            }
        } else {
            selection = item.url
            viewing = item.url
        }
    }

    private func readDirectory() async {
        let request = revision
        loading = true
        do {
            if access == nil {
                let source = root
                let resolved = try await Task.detached(priority: .userInitiated) {
                    try DirectoryAccess.open(source)
                }.value
                guard !Task.isCancelled, request == revision else { return }
                access = resolved.access
                if resolved.isStale || resolved.access.url.standardizedFileURL.path != root.path {
                    if let id = try? DiskFolders.shared.add(resolved.access.url, replacing: root.id), id != root.id {
                        select(.diskFolder(id))
                        return
                    }
                }
            }
            guard let access, let directory = directory else { return }
            if monitor == nil {
                let watcher = DiskDirectoryWatch()
                let changes = await watcher.start(directory)
                guard !Task.isCancelled, request == revision else {
                    await watcher.stop()
                    return
                }
                monitor = watcher
                changeTask = Task {
                    for await _ in changes {
                        if self.directory == directory { revision += 1 }
                    }
                }
            }
            let sort = model.grid.sortOption
            let worker = Task.detached(priority: .userInitiated) {
                try DiskListing(directory: directory, root: access.url, order: sort)
            }
            let snapshot = try await withTaskCancellationHandler {
                try await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled, request == revision else { return }
            failure = nil
            listing = snapshot
        } catch {
            guard !Task.isCancelled, request == revision else { return }
            stopWatching()
            listing = nil
            viewing = nil
            results = DiskResults()
            selection = nil
            preview = nil
            failure = Copy.Library.diskBrowserReadFailurePrefix + "\n" + error.localizedDescription
            access = nil
            loading = false
        }
    }

    private func updateResults(_ request: DisplayRequest) async {
        guard let snapshot = listing, snapshot.id == request.listingID else { return }
        do {
            let updated = try await display(snapshot, request: request)
            guard !Task.isCancelled, request == displayRequest else { return }
            apply(updated, from: snapshot)
        } catch is CancellationError {
            return
        } catch {
            guard request == displayRequest else { return }
            failure = error.localizedDescription
            loading = false
        }
    }

    private func display(
        _ snapshot: DiskListing,
        request: DisplayRequest
    ) async throws -> (listing: DiskListing, results: DiskResults) {
        let worker = Task.detached(priority: .userInitiated) {
            () throws -> (listing: DiskListing, results: DiskResults) in
            var ordered = snapshot
            let visible = try ordered.results(sort: request.sort, filter: request.filter, query: request.query)
            return (ordered, try DiskResults(visible))
        }
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    private func apply(_ updated: (listing: DiskListing, results: DiskResults), from snapshot: DiskListing) {
        if snapshot.order != updated.listing.order { listing = updated.listing }
        if let viewing, updated.results.fileIndex(for: viewing) == nil { self.viewing = nil }
        if let selection, updated.results.row(for: selection) == nil { self.selection = nil }
        if let preview, updated.results.fileIndex(for: preview) == nil { self.preview = nil }
        results = updated.results
        loading = false
    }
}
