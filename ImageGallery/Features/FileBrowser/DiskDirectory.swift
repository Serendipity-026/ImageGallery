//
//  DiskDirectory.swift
//  ImageGallery
//
//  File-system engine behind the local-folder browser: scoped directory
//  access, directory listing/sorting/filtering and change monitoring.
//

import Foundation

// Retain access while the view, preview or an outstanding scan uses the root.
nonisolated final class DirectoryAccess: Sendable {
    let url: URL
    private let scoped: Bool
    static func open(_ root: DiskFolder) throws -> (access: DirectoryAccess, isStale: Bool) {
        if root.isVolume {
            return (DirectoryAccess(URL(fileURLWithPath: root.path, isDirectory: true)), false)
        }
        return try resolve(root.bookmark)
    }

    func directory(_ path: [String]) -> URL {
        path.reduce(url) { $0.appendingPathComponent($1, isDirectory: true) }
    }

    static func resolve(_ bookmark: Data) throws -> (access: DirectoryAccess, isStale: Bool) {
        var stale = false
        let url = try URL(
            resolvingBookmarkData: bookmark,
            options: [.withSecurityScope, .withoutUI, .withoutMounting],
            relativeTo: nil, bookmarkDataIsStale: &stale)
        return (DirectoryAccess(url), stale)
    }

    private init(_ url: URL) {
        self.url = url
        scoped = url.startAccessingSecurityScopedResource()
    }
    deinit { if scoped { url.stopAccessingSecurityScopedResource() } }
}

nonisolated struct DiskItem: Identifiable, Sendable, Hashable {
    let url: URL
    let directory: Bool
    let size: Int?
    let modified: Date?
    var id: URL { url }
    var name: String { url.lastPathComponent }

    static func read(
        _ directory: URL, root: URL, directoriesOnly: Bool = false,
        sort: SortOption = .filenameAsc
    ) throws -> [Self] {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        guard directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents.starts(with: base)
        else { throw CocoaError(.fileReadNoPermission) }
        var keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey]
        if !directoriesOnly {
            keys.formUnion([.isRegularFileKey, .fileSizeKey, .contentModificationDateKey])
        }
        try Task.checkCancellation()
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
        var items: [Self] = []
        for url in urls {
            try Task.checkCancellation()
            guard let values = try? url.resourceValues(forKeys: keys),
                values.isSymbolicLink != true,
                values.isDirectory == true || values.isRegularFile == true
            else { continue }
            let folder = values.isDirectory == true && values.isPackage != true
            if directoriesOnly && !folder { continue }
            items.append(
                Self(
                    url: url, directory: folder, size: folder ? nil : values.fileSize,
                    modified: values.contentModificationDate))
        }
        try Task.checkCancellation()
        return try ordered(items, by: sort)
    }

    static func ordered(_ items: [Self], by sort: SortOption) throws -> [Self] {
        try items.sorted {
            try Task.checkCancellation()
            if $0.directory != $1.directory { return $0.directory }
            if !$0.directory {
                switch sort {
                case .fileSizeAsc, .fileSizeDesc:
                    let a = $0.size ?? 0
                    let b = $1.size ?? 0
                    if a != b { return sort == .fileSizeAsc ? a < b : a > b }
                case .importedAtAsc, .importedAtDesc:
                    let a = $0.modified ?? .distantPast
                    let b = $1.modified ?? .distantPast
                    if a != b { return sort == .importedAtAsc ? a < b : a > b }
                default: break
                }
            }
            return $0.name.localizedStandardCompare($1.name)
                == (sort == .filenameDesc ? .orderedDescending : .orderedAscending)
        }
    }
}

/// A single directory listing. Search and filter changes share the same
/// ordered array until the user changes sort order or the directory changes.
nonisolated struct DiskListing: Sendable {
    let id = UUID()
    private(set) var entries: [DiskItem]
    private(set) var order: SortOption

    init(directory: URL, root: URL, order: SortOption) throws {
        entries = try DiskItem.read(directory, root: root, sort: order)
        self.order = order
    }

    mutating func results(sort: SortOption, filter: FilterState, query: String) throws -> [DiskItem] {
        try Task.checkCancellation()
        if order != sort {
            entries = try DiskItem.ordered(entries, by: sort)
            order = sort
        }
        guard
            !query.isEmpty || !filter.mediaKinds.isEmpty || filter.sizeRange != nil
                || !filter.documentFormats.isEmpty
        else { return entries }
        return try entries.filter { item in
            try Task.checkCancellation()
            if !query.isEmpty && !item.name.localizedStandardContains(query) { return false }
            if item.directory { return true }
            if !filter.mediaKinds.isEmpty {
                guard let kind = LibraryMediaKind.candidate(for: item.url),
                    filter.mediaKinds.contains(kind)
                else { return false }
            }
            if let range = filter.sizeRange, !range.contains(Int64(item.size ?? 0)) { return false }
            return filter.documentFormats.isEmpty || filter.documentFormats.contains { $0.matches(item.url) }
        }
    }
}

/// Publish both navigation orders and their lookup table together. Folders
/// participate in keyboard selection but never in Quick Look or the viewer.
nonisolated struct DiskResults: Sendable {
    private struct Position: Sendable {
        let row: Int
        let file: Int?
    }

    private(set) var items: [DiskItem] = []
    private(set) var files: [URL] = []
    private var positions: [URL: Position] = [:]

    init() {}

    init(_ items: [DiskItem]) throws {
        self.items = items
        positions.reserveCapacity(items.count)
        for (row, item) in items.enumerated() {
            try Task.checkCancellation()
            positions[item.url] = Position(row: row, file: item.directory ? nil : files.count)
            if !item.directory { files.append(item.url) }
        }
    }

    func row(for url: URL?) -> Int? {
        url.flatMap { positions[$0]?.row }
    }

    func fileIndex(for url: URL?) -> Int? {
        url.flatMap { positions[$0]?.file }
    }

    func item(for url: URL?) -> DiskItem? {
        row(for: url).map { items[$0] }
    }

    func adjacent(to url: URL?, offset: Int) -> URL? {
        guard let current = fileIndex(for: url), files.indices.contains(current + offset) else { return nil }
        return files[current + offset]
    }
}

/// Opening a directory (especially on a removable volume) and synchronizing
/// with the file monitor's dispatch queue must stay off the main actor.
actor DiskDirectoryWatch {
    private var monitor: PhotoLibraryFileMonitor?
    private let changes = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

    func start(_ directory: URL, initial: Bool = false) -> AsyncStream<Void> {
        let source = PhotoLibraryFileMonitor()
        let output = changes.continuation
        try? source.start(directory: directory) { output.yield(()) }
        monitor = source
        if initial { output.yield(()) }
        return changes.stream
    }

    func stop() {
        monitor = nil
        changes.continuation.finish()
    }
}
