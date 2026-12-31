import SwiftUI
import QuickLook

struct DiskBrowser: View {
    let root: DiskFolder
    let path: [String]
    @Bindable var model: ContentViewModel
    @Binding var showingSearch: Bool
    @State private var query = ""
    let select: (SidebarSelection) -> Void
    @State private var access: DirectoryAccess?
    private var directory: URL? { access?.directory(path) }
    @State private var items: [DiskItem] = []
    @State private var previewURLs: [URL] = []
    @State private var selection: URL?
    @State private var preview: URL?
    private var grid: Bool { model.viewMode == .grid }
    private var tileWidth: CGFloat { model.grid.thumbnailSize }
    @State private var viewing: URL?
    @FocusState private var gridFocused: Bool
    @State private var failure: String?
    @State private var loading = true
    @State private var revision = 0
    @State private var monitor: DiskDirectoryWatch?
    @State private var changeTask: Task<Void, Never>?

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
                        DiskFolders.shared.choose(replacing: root.isVolume ? nil : root.id, at: directory) { select(.diskFolder($0)) }
                    }
                }
            } else if loading && items.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if items.isEmpty {
                if !query.isEmpty || model.filterState.isActive {
                    ContentUnavailableView {
                        Label(Copy.Library.diskBrowserNoMatchingFiles, systemImage: "magnifyingglass")
                    } actions: {
                        Button(Copy.Library.diskBrowserClearSearchAndFilters) { query = ""; model.filterState = FilterState() }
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
                    .quickLookPreview($preview, in: previewURLs)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .disabled(viewing != nil)
        .accessibilityHidden(viewing != nil)
        .overlay {
            if let viewing, let index = previewURLs.firstIndex(of: viewing),
               let item = items.first(where: { $0.url == viewing }) {
                DiskAssetViewer(item: item, index: index, count: previewURLs.count) { offset in
                    let next = index + offset
                    guard previewURLs.indices.contains(next) else { return }
                    selection = previewURLs[next]
                    self.viewing = selection
                } close: { self.viewing = nil }
            }
        }
        .background {
            if viewing == nil {
                Group {
                    Button(Copy.Library.diskBrowserEnclosingFolder) { select(.diskFolder(root.id, Array(path.dropLast()))) }
                        .disabled(path.isEmpty).keyboardShortcut(.upArrow, modifiers: .command)
                    Button(Copy.Library.diskBrowserQuickLook) { preview = selection }
                        .disabled(selection.map { !previewURLs.contains($0) } ?? true)
                        .keyboardShortcut(.space, modifiers: [])
                    Button(Copy.Library.diskBrowserRefresh) { revision += 1 }.keyboardShortcut("r")
                }
                .frame(width: 0, height: 0).clipped().opacity(0).accessibilityHidden(true)
            }
        }
        .popover(isPresented: $showingSearch, attachmentAnchor: .point(.topTrailing)) {
            TextField(Copy.Library.diskBrowserSearchPlaceholder, text: $query)
                .textFieldStyle(.roundedBorder).frame(width: 260).padding(Spacing.md)
                .onSubmit { showingSearch = false }
        }
        .onChange(of: viewing) { _, value in model.diskViewerURL = value }
        .onChange(of: query) { revision += 1 }
        .onChange(of: model.grid.sortOption) { revision += 1 }
        .onChange(of: model.filterState) { revision += 1 }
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
        .contextMenu(forSelectionType: URL.self) { _ in } primaryAction: { ids in
            if let item = items.first(where: { ids.contains($0.url) }) { open(item) }
        }
        .onKeyPress(.return) {
            guard let item = items.first(where: { $0.url == selection }) else { return .ignored }
            open(item)
            return .handled
        }
    }

    @ViewBuilder private func menu(_ item: DiskItem) -> some View {
        Button(item.directory ? Copy.Library.diskBrowserOpenFolder : Copy.Library.diskBrowserOpenFile) { open(item) }
        if !item.directory {
            Button(Copy.Library.diskBrowserQuickLook) { selection = item.url; preview = item.url }
        }
        Button(Copy.Navigation.revealInFinder) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
    }

    private func fileGrid(_ reader: ScrollViewProxy) -> some View {
        GeometryReader { geometry in
            let columns = max(1, Int((geometry.size.width - 20) / (tileWidth + 16)))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.lg), count: columns), spacing: 18) {
                    ForEach(items) { item in
                        DiskTile(item: item, selected: selection == item.id, height: tileWidth * 0.76)
                            .id(item.id)
                            .onTapGesture(count: 2) { open(item) }
                            .onTapGesture { selection = item.id; gridFocused = true }
                            .accessibilityAction { open(item) }
                            .contextMenu { menu(item) }
                    }
                }.padding(18)
            }
            .focusable().focusEffectDisabled().focused($gridFocused)
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .return]) { key in
                guard viewing == nil, !items.isEmpty, key.modifiers.isDisjoint(with: [.command, .option]) else { return .ignored }
                let current = items.firstIndex { $0.id == selection }
                if key.key == .return {
                    if let current { open(items[current]) }
                    return .handled
                }
                let delta = key.key == .leftArrow ? -1 : key.key == .rightArrow ? 1 : key.key == .upArrow ? -columns : columns
                let next = current.map { min(items.count - 1, max(0, $0 + delta)) } ?? 0
                selection = items[next].id
                reader.scrollTo(items[next].id)
                return .handled
            }
        }
    }

    private func open(_ item: DiskItem) {
        if item.directory { select(.diskFolder(root.id, path + [item.name])) }
        else { selection = item.url; viewing = item.url }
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
            let filter = model.filterState
            let keyword = query
            let worker = Task.detached(priority: .userInitiated) {
                let entries = try DiskItem.read(directory, root: access.url, sort: sort, filter: filter, query: keyword)
                return (items: entries, files: entries.filter { !$0.directory }.map(\.url))
            }
            let result = try await withTaskCancellationHandler {
                try await worker.value
            } onCancel: { worker.cancel() }
            guard !Task.isCancelled, request == revision else { return }
            if let viewing, !result.files.contains(viewing) { self.viewing = nil }
            items = result.items
            previewURLs = result.files
            if let selection, !items.contains(where: { $0.url == selection }) { self.selection = nil }
            if let preview, !items.contains(where: { $0.url == preview }) { self.preview = nil }
            failure = nil
        } catch {
            guard !Task.isCancelled, request == revision else { return }
            stopWatching()
            viewing = nil
            items = []
            previewURLs = []
            selection = nil
            preview = nil
            failure = Copy.Library.diskBrowserReadFailurePrefix + "\n" + error.localizedDescription
            access = nil
        }
        loading = false
    }
}
