//
//  DiskFolders.swift
//  ImageGallery
//
//  User-authorized local folders and mounted volumes shown in the sidebar.
//  The store lives in Services so Presentation, Features and Scenes can resolve
//  roots without depending upward on the FileBrowser feature.
//

import AppKit
import Observation

nonisolated struct DiskFolder: Identifiable, Codable, Hashable {
    let id: UUID
    let path: String
    let bookmark: Data
    var volumeName: String? = nil
    var isVolume: Bool { volumeName != nil }
    var name: String { volumeName ?? URL(fileURLWithPath: path, isDirectory: true).lastPathComponent }
}

@Observable @MainActor
final class DiskFolders {
    static let shared = DiskFolders(defaults: AppRuntimeEnvironment.userDefaults())
    private let defaults: UserDefaults
    private let key = "fileBrowser.roots.v1"
    private(set) var roots: [DiskFolder]
    private(set) var volumes: [DiskFolder] = []
    // Bookmarks grant access to real locations. Only mounted volumes are roots.
    var sources: [DiskFolder] { volumes }
    var error: String?

    func refreshVolumes() async {
        let mounted = await Task.detached(priority: .utility) {
            let keys: Set<URLResourceKey> = [.volumeLocalizedNameKey, .volumeUUIDStringKey]
            let urls =
                FileManager.default.mountedVolumeURLs(
                    includingResourceValuesForKeys: Array(keys),
                    options: [.skipHiddenVolumes]) ?? []
            return urls.compactMap { url -> DiskFolder? in
                guard url.path == "/" || url.deletingLastPathComponent().path == "/Volumes" else { return nil }
                let info = try? url.resourceValues(forKeys: keys)
                let name = info?.volumeLocalizedName ?? (url.path == "/" ? "Macintosh HD" : url.lastPathComponent)
                return DiskFolder(
                    id: info?.volumeUUIDString.flatMap(UUID.init(uuidString:)) ?? UUID(),
                    path: url.path, bookmark: Data(), volumeName: name)
            }.sorted { $0.path < $1.path }
        }.value
        guard !Task.isCancelled else { return }
        volumes = mounted
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        roots = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([DiskFolder].self, from: $0) } ?? []
    }

    func root(_ id: UUID) -> DiskFolder? {
        roots.first { $0.id == id } ?? volumes.first { $0.id == id }
    }

    func choose(replacing id: UUID? = nil, at directory: URL? = nil, selected: @escaping (UUID) -> Void) {
        let panel = NSOpenPanel()
        panel.directoryURL = directory
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.message = Copy.Library.diskFolderChooseMessage
        panel.prompt = Copy.Library.diskFolderChoosePrompt
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do { selected(try self.add(url, replacing: id)) } catch { self.error = error.localizedDescription }
        }
    }

    @discardableResult
    func add(_ url: URL, replacing id: UUID? = nil) throws -> UUID {
        let path = url.standardizedFileURL.path
        let existing = roots.first { $0.path == path }?.id
        let target = existing ?? id ?? UUID()
        let entry = DiskFolder(id: target, path: path, bookmark: try SecurityScopedBookmark.create(url: url))
        var next = roots.filter { $0.id != id || id == target }
        if let index = next.firstIndex(where: { $0.id == target }) {
            next[index] = entry
        } else {
            next.append(entry)
        }
        try save(next)
        return target
    }

    func remove(_ id: UUID) {
        do { try save(roots.filter { $0.id != id }) } catch { self.error = error.localizedDescription }
    }

    private func save(_ entries: [DiskFolder]) throws {
        defaults.set(try JSONEncoder().encode(entries), forKey: key)
        roots = entries
    }
}
