//
//  AlbumPresentation.swift
//  ImageGallery
//
//  Album-only presentation preferences. These intentionally remain outside
//  the library schema: changing a cover or display order must not require a
//  SwiftData migration or alter the user's photo data.
//

import Foundation

enum AlbumSortMode: String, CaseIterable, Identifiable, Sendable {
    case manual
    case name
    case newestCreated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: String(localized: "albumSortManual", defaultValue: "手动排序")
        case .name: String(localized: "albumSortName", defaultValue: "名称")
        case .newestCreated: String(localized: "albumSortNewestCreated", defaultValue: "最近创建")
        }
    }
}

enum AlbumPresentationPolicy {
    static func ordered(
        _ albums: [Folder],
        mode: AlbumSortMode,
        pinnedIDs: Set<UUID>
    ) -> [Folder] {
        albums.sorted { lhs, rhs in
            let lhsPinned = pinnedIDs.contains(lhs.id)
            let rhsPinned = pinnedIDs.contains(rhs.id)
            if lhsPinned != rhsPinned { return lhsPinned }

            switch mode {
            case .manual:
                if lhs.order != rhs.order { return lhs.order < rhs.order }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            case .name:
                let comparison = lhs.name.localizedStandardCompare(rhs.name)
                if comparison != .orderedSame { return comparison == .orderedAscending }
            case .newestCreated:
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
