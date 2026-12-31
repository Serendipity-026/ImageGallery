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
        let url = try URL(resolvingBookmarkData: bookmark,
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

    static func read(_ directory: URL, root: URL, directoriesOnly: Bool = false,
                     sort: SortOption = .filenameAsc, filter: FilterState = FilterState(), query: String = "") throws -> [Self] {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        guard directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents.starts(with: base)
        else { throw CocoaError(.fileReadNoPermission) }
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey,
            .isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        let urls = try FileManager.default.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
        var items: [Self] = []
        for url in urls {
            try Task.checkCancellation()
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isSymbolicLink != true,
                  values.isDirectory == true || values.isRegularFile == true else { continue }
            let folder = values.isDirectory == true && values.isPackage != true
            if directoriesOnly && !folder { continue }
            if !query.isEmpty && !url.lastPathComponent.localizedStandardContains(query) { continue }
            if !folder {
                if !filter.mediaKinds.isEmpty {
                    guard let kind = LibraryMediaKind.candidate(for: url), filter.mediaKinds.contains(kind) else { continue }
                }
                if let range = filter.sizeRange, !range.contains(Int64(values.fileSize ?? 0)) { continue }
                if !filter.documentFormats.isEmpty && !filter.documentFormats.contains(where: { $0.matches(url) }) { continue }
            }
            items.append(Self(url: url, directory: folder, size: folder ? nil : values.fileSize,
                              modified: values.contentModificationDate))
        }
        return items.sorted {
            if $0.directory != $1.directory { return $0.directory }
            if !$0.directory {
                switch sort {
                case .fileSizeAsc, .fileSizeDesc:
                    let a = $0.size ?? 0, b = $1.size ?? 0
                    if a != b { return sort == .fileSizeAsc ? a < b : a > b }
                case .importedAtAsc, .importedAtDesc:
                    let a = $0.modified ?? .distantPast, b = $1.modified ?? .distantPast
                    if a != b { return sort == .importedAtAsc ? a < b : a > b }
                default: break
                }
            }
            return $0.name.localizedStandardCompare($1.name) == (sort == .filenameDesc ? .orderedDescending : .orderedAscending)
        }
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
