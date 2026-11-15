//
//  AlbumFolderPresentation.swift
//  ImageGallery
//
//  Album folders are presentation structure, not photo data. Keeping them in
//  preferences lets an existing library gain nested organization without a
//  destructive SwiftData migration or changes to album membership.
//

import Foundation

struct AlbumFolder: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var parentID: UUID?
    var order: Int

    init(id: UUID = UUID(), name: String, parentID: UUID? = nil, order: Int = 0) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.order = order
    }
}

struct AlbumFolderState: Codable, Equatable, Sendable {
    var folders: [AlbumFolder] = []
    /// Album UUID string -> containing album-folder UUID string.
    var albumFolderIDs: [String: String] = [:]

    init(folders: [AlbumFolder] = [], albumFolderIDs: [String: String] = [:]) {
        self.folders = folders
        self.albumFolderIDs = albumFolderIDs
    }

    static let empty = AlbumFolderState()

    init(data: Data?) {
        guard let data,
              let decoded = try? JSONDecoder().decode(AlbumFolderState.self, from: data) else {
            self = .empty
            return
        }
        self = decoded
    }

    func encodedData() -> Data? {
        try? JSONEncoder().encode(self)
    }

    func folders(in parentID: UUID?) -> [AlbumFolder] {
        folders
            .filter { $0.parentID == parentID }
            .sorted {
                if $0.order != $1.order { return $0.order < $1.order }
                let comparison = $0.name.localizedStandardCompare($1.name)
                if comparison != .orderedSame { return comparison == .orderedAscending }
                return $0.id.uuidString < $1.id.uuidString
            }
    }

    func albumFolderID(for albumID: UUID) -> UUID? {
        guard let rawID = albumFolderIDs[albumID.uuidString] else { return nil }
        return UUID(uuidString: rawID)
    }

    func flattenedFolders() -> [AlbumFolder] {
        flatten(parentID: nil)
    }

    func displayPath(for folder: AlbumFolder) -> String {
        var components = [folder.name]
        var parentID = folder.parentID
        var visited = Set<UUID>([folder.id])
        while let id = parentID,
              let parent = folders.first(where: { $0.id == id }),
              visited.insert(id).inserted {
            components.append(parent.name)
            parentID = parent.parentID
        }
        return components.reversed().joined(separator: " / ")
    }

    mutating func addFolder(named name: String, parentID: UUID? = nil) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let nextOrder = (folders(in: parentID).map(\.order).max() ?? -1) + 1
        folders.append(AlbumFolder(name: trimmed, parentID: parentID, order: nextOrder))
    }

    mutating func assign(albumID: UUID, to folderID: UUID?) {
        if let folderID, folders.contains(where: { $0.id == folderID }) {
            albumFolderIDs[albumID.uuidString] = folderID.uuidString
        } else {
            albumFolderIDs.removeValue(forKey: albumID.uuidString)
        }
    }

    mutating func removeFolder(id: UUID) {
        guard let removed = folders.first(where: { $0.id == id }) else { return }
        // Releasing a folder preserves every album. Direct child folders and
        // its assigned albums move one level up, matching Finder semantics.
        for index in folders.indices where folders[index].parentID == id {
            folders[index].parentID = removed.parentID
        }
        for (albumID, rawFolderID) in albumFolderIDs where rawFolderID == id.uuidString {
            if let parentID = removed.parentID {
                albumFolderIDs[albumID] = parentID.uuidString
            } else {
                albumFolderIDs.removeValue(forKey: albumID)
            }
        }
        folders.removeAll { $0.id == id }
    }

    mutating func normalize(for albums: [Folder]) {
        let validFolderIDs = Set(folders.map(\.id))
        let validAlbumIDs = Set(albums.map(\.id.uuidString))
        albumFolderIDs = albumFolderIDs.filter { validAlbumIDs.contains($0.key) && validFolderIDs.contains(UUID(uuidString: $0.value) ?? UUID()) }
        // A malformed restored parent relationship must not make a subtree
        // invisible. Return it to the top level instead.
        for index in folders.indices where folders[index].parentID.map({ !validFolderIDs.contains($0) }) == true {
            folders[index].parentID = nil
        }
    }

    private func flatten(parentID: UUID?) -> [AlbumFolder] {
        folders(in: parentID).flatMap { folder in
            [folder] + flatten(parentID: folder.id)
        }
    }
}
