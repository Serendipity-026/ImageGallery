import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct DiskFolderTests {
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
        #expect(try DiskItem.read(root, root: root, sort: .filenameDesc, query: "xyz").map(\.name) == ["A10.xyz", "A2.xyz"])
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
        #expect(SidebarSelection.diskFolder(id).browsingRestorationKey != SidebarSelection.folder(id).browsingRestorationKey)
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
