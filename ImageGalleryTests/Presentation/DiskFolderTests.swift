import AppKit
import Testing

@testable import ImageGallery

@MainActor
struct DiskFolderTests {
    @Test func navigationSkipsFoldersAndReindexesAfterChanges() throws {
        let root = URL(fileURLWithPath: "/tmp", isDirectory: true)
        func entry(_ name: String, folder: Bool = false) -> DiskItem {
            DiskItem(
                url: root.appendingPathComponent(name, isDirectory: folder),
                directory: folder, size: nil, modified: nil)
        }
        let folder = entry("Nested", folder: true)
        let first = entry("first.pdf")
        let last = entry("last.mov")
        let original = try DiskResults([folder, first, last])
        #expect(original.row(for: folder.url) == 0)
        #expect(original.fileIndex(for: folder.url) == nil)
        #expect(original.fileIndex(for: first.url) == 0)
        #expect(original.adjacent(to: first.url, offset: -1) == nil)
        #expect(original.adjacent(to: first.url, offset: 1) == last.url)
        #expect(original.adjacent(to: last.url, offset: 1) == nil)
        let updated = try DiskResults([folder, last])
        #expect(updated.item(for: first.url) == nil)
        #expect(updated.fileIndex(for: last.url) == 0)
        #expect(updated.row(for: last.url) == 1)
        #expect(updated.adjacent(to: last.url, offset: -1) == nil)
    }

    @Test func largeFolderNavigationUsesVisibleOrder() throws {
        let root = URL(fileURLWithPath: "/tmp", isDirectory: true)
        let entries = (0..<10_000).map { (number: Int) in
            DiskItem(
                url: root.appendingPathComponent("file-\(number).png", isDirectory: false),
                directory: false, size: number, modified: nil)
        }
        let results = try DiskResults(entries)
        var current: URL? = entries.last?.url
        for _ in 1..<entries.count { current = results.adjacent(to: current, offset: -1) }
        #expect(current == entries.first?.url)
        #expect(results.item(for: entries.last?.url)?.size == 9999)
    }

    @Test func searchSortAndFilterReuseDirectoryUntilRefresh() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data([1, 2]).write(to: root.appendingPathComponent("Page10.pdf"))
        try Data([3]).write(to: root.appendingPathComponent("Page2.md"))
        var listing = try DiskListing(directory: root, root: root, order: .filenameAsc)
        let originalID = listing.id
        try Data([4]).write(to: root.appendingPathComponent("Page3.pdf"))
        var filter = FilterState()
        filter.documentFormats = [.pdf]
        let matches = try listing.results(sort: .filenameAsc, filter: filter, query: "page")
        #expect(matches.map(\.name) == ["Page10.pdf"])
        let bySize = try listing.results(sort: .fileSizeDesc, filter: FilterState(), query: "")
        #expect(bySize.map(\.name) == ["Page10.pdf", "Page2.md"])
        #expect(listing.id == originalID)
        #expect(listing.order == .fileSizeDesc)
        let refreshed = try DiskListing(directory: root, root: root, order: .filenameAsc)
        #expect(refreshed.id != originalID)
        #expect(refreshed.entries.map(\.name) == ["Page2.md", "Page3.pdf", "Page10.pdf"])
    }

    @Test func newFolderAppearsOneLevelBelowWatchedVolume() async throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let diskURL = base.appendingPathComponent("Serendipity", isDirectory: true)
        try fm.createDirectory(at: diskURL, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        try fm.createDirectory(at: diskURL.appendingPathComponent("Existing"), withIntermediateDirectories: false)
        let disk = DiskFolder(id: UUID(), path: diskURL.path, bookmark: Data(), volumeName: "Serendipity")
        let hierarchy = DiskHierarchy(volumes: [disk], grants: [])
        let tree = DiskTree()
        let node = hierarchy.node(disk)
        tree.toggle(node)
        let watch = Task { await tree.watch(node) }
        defer { watch.cancel() }
        for _ in 0..<60 {
            if tree.rows(hierarchy).count == 2 { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(tree.rows(hierarchy).map(\.title) == ["Serendipity", "Existing"])
        try fm.createDirectory(at: diskURL.appendingPathComponent("Project/Notes"), withIntermediateDirectories: true)
        for _ in 0..<60 {
            if tree.rows(hierarchy).count == 3 { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(tree.rows(hierarchy).map(\.title) == ["Serendipity", "Existing", "Project"])
        #expect(tree.rows(hierarchy).last?.id == .diskFolder(disk.id, ["Project"]))
        tree.toggle(node)
        #expect(tree.rows(hierarchy).map(\.title) == ["Serendipity"])
    }

    @Test func authorizedFoldersAppearOnlyBelowTheirMountedVolume() throws {
        let startup = DiskFolder(id: UUID(), path: "/", bookmark: Data(), volumeName: "Macintosh HD")
        let disk = DiskFolder(id: UUID(), path: "/Volumes/Serendipity", bookmark: Data(), volumeName: "Serendipity")
        let project = DiskFolder(id: UUID(), path: disk.path + "/Project", bookmark: Data())
        let notes = DiskFolder(id: UUID(), path: project.path + "/Notes", bookmark: Data())
        let offline = DiskFolder(id: UUID(), path: "/Volumes/Serendipity2/Other", bookmark: Data())
        let tree = DiskTree()
        let hierarchy = DiskHierarchy(volumes: [startup, disk], grants: [notes, project, offline])
        #expect(hierarchy.node(at: notes.path)?.id == .diskFolder(notes.id))
        #expect(hierarchy.node(at: project.path + "/Images")?.id == .diskFolder(project.id, ["Images"]))
        #expect(hierarchy.node(at: offline.path) == nil)
        tree.reveal(.diskFolder(notes.id), in: hierarchy)
        #expect(tree.rows(hierarchy).map(\.title) == ["Macintosh HD", "Serendipity"])
        let volume = try #require(tree.rows(hierarchy).last)
        tree.toggle(volume)
        #expect(tree.rows(hierarchy).map(\.title) == ["Macintosh HD", "Serendipity", "Project"])
        let child = try #require(tree.rows(hierarchy).last)
        #expect(child.id == .diskFolder(project.id))
        tree.toggle(child)
        #expect(tree.rows(hierarchy).map(\.depth) == [0, 0, 1, 2])
        #expect(tree.rows(hierarchy).last?.id == .diskFolder(notes.id))
        tree.toggle(volume)
        #expect(tree.rows(hierarchy).count == 2)
        let disconnected = DiskHierarchy(volumes: [startup], grants: [notes, project, offline])
        #expect(disconnected.branches.isEmpty)
        #expect(tree.rows(disconnected).map(\.title) == ["Macintosh HD"])
    }

    @Test func externalChangeDiscardsAllOldSizesOnlyForThatFile() {
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/image.png")
        let other = URL(fileURLWithPath: "/tmp/other.png")
        let image = NSImage(size: NSSize(width: 2, height: 2))
        cache.set(image, url: url, maxPixelSize: 256)
        cache.set(image, url: other, maxPixelSize: 256)
        cache.validateExternalFile(url: url, modified: .distantPast, size: 5)
        cache.set(image, url: url, maxPixelSize: 512)
        cache.validateExternalFile(url: url, modified: .distantPast, size: 5)
        #expect(cache.contains(url: url, maxPixelSize: 256))
        cache.validateExternalFile(url: url, modified: .now, size: 5)
        #expect(!cache.contains(url: url, maxPixelSize: 256))
        #expect(!cache.contains(url: url, maxPixelSize: 512))
        #expect(cache.contains(url: other, maxPixelSize: 256))
    }

    @Test func oneLevelIncludesUnknownFilesAndExcludesEscapingLinks() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let root = base.appendingPathComponent("root", isDirectory: true)
        let child = root.appendingPathComponent("nested", isDirectory: true)
        try fm.createDirectory(at: child, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        for name in ["A10.xyz", "A2.xyz", "no-extension", ".hidden", "nested/notes.md"] {
            try Data([1]).write(to: root.appendingPathComponent(name))
        }
        let link = root.appendingPathComponent("outside")
        try fm.createSymbolicLink(at: link, withDestinationURL: base)
        let items = try DiskItem.read(root, root: root)
        #expect(items.map(\.name) == ["nested", "A2.xyz", "A10.xyz", "no-extension"])
        #expect(try DiskItem.read(root, root: root, directoriesOnly: true).map(\.name) == ["nested"])
        var listing = try DiskListing(directory: root, root: root, order: .filenameAsc)
        #expect(
            try listing.results(sort: .filenameDesc, filter: FilterState(), query: "xyz").map(\.name) == [
                "A10.xyz", "A2.xyz",
            ])
        #expect(try DiskItem.read(child, root: root).map(\.name) == ["notes.md"])
        #expect(throws: CocoaError.self) { try DiskItem.read(link, root: root) }
    }

    @Test func invalidBookmarkAndMissingDirectoryFailInsteadOfShowingEmpty() {
        #expect(throws: (any Error).self) { try DirectoryAccess.resolve(Data()) }
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        #expect(throws: (any Error).self) { try DiskItem.read(missing, root: missing) }
    }

    @Test func diskSelectionIsSeparateFromAlbumsAndLibraryResults() {
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let id = UUID()
        model.sidebarSelection = .diskFolder(id)
        #expect(model.serializeSelection(model.sidebarSelection) == "disk:\(id.uuidString)")
        #expect(
            SidebarSelection.diskFolder(id).browsingRestorationKey != SidebarSelection.folder(id).browsingRestorationKey
        )
        #expect(model.grid.visiblePhotos.isEmpty)
        #expect(WorkspaceSubtitlePolicy.subtitle(for: model.sidebarSelection, selectedCount: 1, totalCount: 4).isEmpty)
    }

    @Test func rememberDeduplicateAndDetachWithoutDeleting() throws {
        let fm = FileManager.default
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        let root = fm.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            defaults.removePersistentDomain(forName: suite)
        }
        let file = root.appendingPathComponent("asset.bin")
        try Data([42]).write(to: file)
        let store = DiskFolders(defaults: defaults)
        let id = try store.add(root)
        #expect(try store.add(root) == id)
        let restored = DiskFolders(defaults: defaults)
        #expect(restored.roots.count == 1)
        let saved = try #require(restored.root(id))
        let resolved = try DirectoryAccess.resolve(saved.bookmark)
        #expect(resolved.access.url.resolvingSymlinksInPath().path == root.resolvingSymlinksInPath().path)
        restored.remove(id)
        #expect(DiskFolders(defaults: defaults).roots.isEmpty)
        #expect(try Data(contentsOf: file) == Data([42]))
    }
}
