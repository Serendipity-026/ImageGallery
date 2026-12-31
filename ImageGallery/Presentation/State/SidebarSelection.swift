//
//  SidebarSelection.swift
//  ImageGallery
//
//  Sidebar selection state.
//  Folder, tag, and smart-folder selections store UUIDs instead of SwiftData
//  model references so deleted objects resolve cleanly on the next fetch.
//

import Foundation

/// 侧边栏选中项类型
enum SidebarSelection: Hashable {
    case diskFolder(UUID, [String] = [])
    case all
    case unfiled
    case duplicates
    case media(LibraryMediaKind)

    // 内置智能文件夹。
    case recent7Days       // 最近 7 天导入
    case largeFiles        // 大图 > 5MB

    case folder(UUID)
    case tag(UUID)
    case albums
    case tags

    case recentlyDeleted

    // 用户自定义智能文件夹。
    case smartFolder(UUID)
}

extension SidebarSelection {
    /// A stable, window-local key for restoring a browsing position. This is
    /// deliberately separate from the sidebar's display title so renaming an
    /// album or tag never loses the user's place.
    var isDiskFolder: Bool {
        if case .diskFolder = self { return true }
        return false
    }

    var browsingRestorationKey: String {
        switch self {
        case .diskFolder(let id, let path): "disk-\(id.uuidString)/" + path.joined(separator: "/")
        case .all: "all"
        case .unfiled: "unfiled"
        case .duplicates: "duplicates"
        case .media(let kind): "media-\(kind.rawValue)"
        case .recent7Days: "recent7Days"
        case .largeFiles: "largeFiles"
        case .folder(let id): "folder-\(id.uuidString)"
        case .tag(let id): "tag-\(id.uuidString)"
        case .albums: "albums"
        case .tags: "tags"
        case .recentlyDeleted: "recentlyDeleted"
        case .smartFolder(let id): "smartFolder-\(id.uuidString)"
        }
    }
}
