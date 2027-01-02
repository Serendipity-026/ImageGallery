//
//  ContentViewModel+Selection.swift
//  ImageGallery
//
//  SidebarSelection persistence helpers.
//

import Foundation

extension ContentViewModel {
    /// Persists a stable navigation identifier for restoration on the next launch.
    @discardableResult
    func persistSelection(_ selection: SidebarSelection?) -> String {
        let key = serializeSelection(selection)
        settings.sidebarSelection = key
        return key
    }

    /// Serializes SidebarSelection
    func serializeSelection(_ selection: SidebarSelection?) -> String {
        guard let selection = selection else { return "all" }
        switch selection {
        case .diskFolder(let id, _): return "disk:\(id.uuidString)"
        case .all: return "all"
        case .unfiled: return "unfiled"
        case .duplicates: return "duplicates"
        case .media(let kind): return "media:\(kind.rawValue)"
        case .recent7Days: return "recent7Days"
        case .largeFiles: return "largeFiles"
        case .albums: return "albums"
        case .tags: return "tags"
        case .folder(let id): return "folder:\(id.uuidString)"
        case .tag(let id): return "tag:\(id.uuidString)"
        case .recentlyDeleted: return "recentlyDeleted"
        case .smartFolder(let id): return "smartFolder:\(id.uuidString)"
        @unknown default: return "all"
        }
    }

    /// Restores SidebarSelection
    /// This intentionally restores folder/tag/smart-folder UUIDs without fetching.
    /// Missing models are handled later by current selection resolution.
    func restoreSelection(_ key: String) -> SidebarSelection? {
        guard modelContext != nil else { return nil }
        switch key {
        case "all": return .all
        case "unfiled": return .unfiled
        case "duplicates": return .duplicates
        case "recent7Days": return .recent7Days
        case "largeFiles": return .largeFiles
        case "albums": return .albums
        case "tags": return .tags
        case "recentlyDeleted": return .recentlyDeleted
        default: return restorePrefixedSelection(key) ?? .all
        }
    }

    private func restorePrefixedSelection(_ key: String) -> SidebarSelection? {
        if key.hasPrefix("disk:"), let id = UUID(uuidString: String(key.dropFirst(5))),
            DiskFolders.shared.root(id) != nil
        {
            return .diskFolder(id)
        }
        if key.hasPrefix("media:"), let kind = LibraryMediaKind(rawValue: String(key.dropFirst(6))) {
            return .media(kind)
        }
        if let uuid = uuid(after: "folder:", in: key) { return .folder(uuid) }
        if let uuid = uuid(after: "tag:", in: key) { return .tag(uuid) }
        if let uuid = uuid(after: "smartFolder:", in: key) { return .smartFolder(uuid) }
        return nil
    }

    private func uuid(after prefix: String, in key: String) -> UUID? {
        guard key.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(key.dropFirst(prefix.count)))
    }
}
