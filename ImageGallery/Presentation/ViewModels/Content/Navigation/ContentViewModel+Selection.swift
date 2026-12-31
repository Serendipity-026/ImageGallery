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

    /// 序列化 SidebarSelection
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
        @unknown default:           return "all"
        }
    }

    /// 恢复 SidebarSelection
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
        default:
            if key.hasPrefix("disk:"), let id = UUID(uuidString: String(key.dropFirst(5))),
               DiskFolders.shared.root(id) != nil { return .diskFolder(id) }
            if key.hasPrefix("media:"), let kind = LibraryMediaKind(rawValue: String(key.dropFirst(6))) {
                return .media(kind)
            }
            if key.hasPrefix("folder:") {
                let uuidStr = String(key.dropFirst(7))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .folder(uuid)
                }
            }
            if key.hasPrefix("tag:") {
                let uuidStr = String(key.dropFirst(4))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .tag(uuid)
                }
            }
            if key.hasPrefix("smartFolder:") {
                let uuidStr = String(key.dropFirst(12))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .smartFolder(uuid)
                }
            }
            return .all
        }
    }
}
