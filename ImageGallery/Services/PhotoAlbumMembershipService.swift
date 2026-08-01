import Foundation
import SwiftData

@MainActor
enum PhotoAlbumMembershipService {
    struct BackfillResult: Equatable {
        let inserted: Int
        let removedOrphans: Int
    }

    /// Converts the released single-folder relation into additive memberships.
    /// Re-running is idempotent and also removes links whose endpoint vanished.
    static func backfillLegacyAssignments(in context: ModelContext) throws -> BackfillResult {
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let albums = try context.fetch(FetchDescriptor<Folder>())
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        let photoIDs = Set(photos.map(\.id))
        let albumIDs = Set(albums.map(\.id))

        var byID = Dictionary(uniqueKeysWithValues: memberships.map { ($0.id, $0) })
        var removedOrphans = 0
        for membership in memberships
        where !photoIDs.contains(membership.photoID) || !albumIDs.contains(membership.albumID) {
            context.delete(membership)
            byID[membership.id] = nil
            removedOrphans += 1
        }

        var inserted = 0
        for photo in photos {
            guard let albumID = photo.folder?.id else { continue }
            let id = PhotoAlbumMembership.identifier(photoID: photo.id, albumID: albumID)
            guard byID[id] == nil else { continue }
            let membership = PhotoAlbumMembership(photoID: photo.id, albumID: albumID)
            context.insert(membership)
            byID[id] = membership
            inserted += 1
        }

        if inserted > 0 || removedOrphans > 0 {
            try context.save()
        }
        return BackfillResult(inserted: inserted, removedOrphans: removedOrphans)
    }

    @discardableResult
    static func add(
        _ photos: [Photo],
        to album: Folder,
        memberships: inout [PhotoAlbumMembership],
        in context: ModelContext
    ) throws -> Int {
        let existing = Set(memberships.map(\.id))
        var inserted = 0
        for photo in photos {
            let id = PhotoAlbumMembership.identifier(photoID: photo.id, albumID: album.id)
            guard !existing.contains(id),
                  !memberships.contains(where: { $0.id == id }) else { continue }
            let membership = PhotoAlbumMembership(photoID: photo.id, albumID: album.id)
            context.insert(membership)
            memberships.append(membership)
            if photo.folder == nil {
                photo.folder = album
            }
            inserted += 1
        }
        if inserted > 0 { try context.save() }
        return inserted
    }

    @discardableResult
    static func remove(
        _ photos: [Photo],
        from album: Folder,
        memberships: inout [PhotoAlbumMembership],
        albumsByID: [UUID: Folder],
        in context: ModelContext
    ) throws -> Int {
        let photoIDs = Set(photos.map(\.id))
        let removed = memberships.filter {
            photoIDs.contains($0.photoID) && $0.albumID == album.id
        }
        guard !removed.isEmpty else { return 0 }
        let removedIDs = Set(removed.map(\.id))
        for membership in removed {
            context.delete(membership)
        }
        memberships.removeAll { removedIDs.contains($0.id) }

        for photo in photos where photo.folder?.id == album.id {
            let replacementID = memberships.first(where: { $0.photoID == photo.id })?.albumID
            photo.folder = replacementID.flatMap { albumsByID[$0] }
        }
        try context.save()
        return removed.count
    }
}
