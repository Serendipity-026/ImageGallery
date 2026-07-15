//
//  MainWindowGridCacheSync.swift
//  ImageGallery
//
//  SwiftData query snapshots are copied into the grid model outside body
//  evaluation, then the grid refresh is debounced through one shared pipeline.
//

import Foundation
import SwiftUI

@MainActor
private final class GridDebounceStorage {
    static let shared = GridDebounceStorage()
    var task: Task<Void, Never>?
    private init() {}
}

extension View {
    @MainActor
    static func postGridChanged() {
        GridDebounceStorage.shared.task?.cancel()
        GridDebounceStorage.shared.task = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        }
    }

    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil
    ) {
        let signpost = PerformanceSignposts.beginGridSnapshotSync()
        defer { PerformanceSignposts.endGridSnapshotSync(signpost) }

        if let allPhotos {
            model.grid.replaceAllPhotos(allPhotos)
        }
        if let folders {
            model.grid.folders = folders
        }
        if let allTags {
            model.grid.allTags = allTags
        }
        if let smartFolders {
            model.grid.smartFoldersCache = smartFolders
        }
        Self.postGridChanged()
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        let photoSnapshot = PhotoMetadataSnapshot(photos: allPhotos)
        return self
            .onChange(of: photoSnapshot) { _, _ in
                // `Photo` is a reference model.  Observe a value snapshot so
                // rating/tag/trash edits invalidate caches even when the
                // `[Photo]` array keeps the same object identities.
                Self.syncGridCache(model: model, allPhotos: allPhotos)
            }
            .onChange(of: folders) { _, new in
                Self.syncGridCache(model: model, folders: new)
            }
            .onChange(of: allTags) { _, new in
                Self.syncGridCache(model: model, allTags: new)
            }
            .onChange(of: smartFolders) { _, new in
                Self.syncGridCache(model: model, smartFolders: new)
            }
    }
}

/// Value snapshot for the fields read by filtering, sorting, searching, and
/// sidebar statistics. It is evaluated only when the root SwiftData view is
/// updated, rather than on every `visiblePhotos` read.
private struct PhotoMetadataSnapshot: Equatable {
    private struct Item: Equatable {
        struct Tag: Equatable {
            let id: UUID
            let name: String
        }

        let id: UUID
        let filename: String
        let fileURL: URL
        let importedAt: Date
        let fileSize: Int64
        let width: Int
        let height: Int
        let note: String
        let folderID: UUID?
        let folderName: String?
        let tags: [Tag]
        let fileHash: String?
        let sortOrder: Int
        let rating: Int
        let trashedAt: Date?

        init(photo: Photo) {
            id = photo.id
            filename = photo.filename
            fileURL = photo.fileURL
            importedAt = photo.importedAt
            fileSize = photo.fileSize
            width = photo.width
            height = photo.height
            note = photo.note
            folderID = photo.folder?.id
            folderName = photo.folder?.name
            tags = photo.tags
                .map { Tag(id: $0.id, name: $0.name) }
                .sorted { $0.id.uuidString < $1.id.uuidString }
            fileHash = photo.fileHash
            sortOrder = photo.sortOrder
            rating = photo.rating
            trashedAt = photo.trashedAt
        }
    }

    private let items: [Item]

    init(photos: [Photo]) {
        items = photos.map(Item.init)
    }
}
