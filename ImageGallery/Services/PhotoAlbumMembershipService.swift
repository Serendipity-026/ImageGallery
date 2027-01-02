//
//  PhotoAlbumMembershipService.swift
//  ImageGallery
//
//  Album membership edits and backfill through isolated model contexts.
//

import Foundation
import SwiftData

@MainActor
enum PhotoAlbumMembershipService {
    enum ChangeError: Error { case missingRecords }

    struct BackfillResult: Equatable {
        let inserted: Int
        let removedOrphans: Int
    }

    /// A failed album edit must not leave changes in the window's shared
    /// context for a later, unrelated save to commit. Pass only stable IDs
    /// across this boundary and publish value snapshots after persistence.
    static func setMembership(
        photoIDs: Set<UUID>,
        albumID: UUID,
        shouldBelong: Bool,
        in container: ModelContainer,
        inserting newAlbum: Folder? = nil,
        beforeSave: () throws -> Void = {}
    ) throws -> [PhotoAlbumMembershipSnapshot] {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        do {
            let photos = try context.fetch(
                FetchDescriptor<Photo>(
                    predicate: #Predicate { photoIDs.contains($0.id) }
                ))
            let albums = try context.fetch(FetchDescriptor<Folder>())
            guard photos.count == photoIDs.count else { throw ChangeError.missingRecords }
            let album: Folder
            if let newAlbum {
                guard shouldBelong, !photos.isEmpty, photos.allSatisfy({ !$0.isInTrash }),
                    newAlbum.id == albumID, newAlbum.modelContext == nil,
                    !albums.contains(where: { $0.id == albumID })
                else { throw ChangeError.missingRecords }
                context.insert(newAlbum)
                album = newAlbum
            } else {
                guard let existing = albums.first(where: { $0.id == albumID }) else { throw ChangeError.missingRecords }
                album = existing
            }
            let publication = LibraryMutationPublication.Transaction(photos: photos)
            var memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
            if shouldBelong {
                _ = try add(photos, to: album, memberships: &memberships, in: context, beforeSave: beforeSave)
            } else {
                _ = try remove(
                    photos, from: album, memberships: &memberships,
                    albumsByID: Dictionary(uniqueKeysWithValues: albums.map { ($0.id, $0) }),
                    in: context, beforeSave: beforeSave
                )
            }
            publication.publish(photos: photos, in: container)
            return memberships.map(PhotoAlbumMembershipSnapshot.init(membership:))
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Converts the released single-folder relation into additive memberships.
    /// Re-running is idempotent and also removes links whose endpoint vanished.
    static func backfillLegacyAssignments(in context: ModelContext) throws -> BackfillResult {
        // Startup must not hold both full SwiftData result sets at once.
        // Collect only identifiers and defer all edits until both scans succeed.
        let albumIDs = try Set(context.fetch(FetchDescriptor<Folder>()).lazy.map(\.id))
        var photoIDs = Set<UUID>()
        var missing: [String: (photoID: UUID, albumID: UUID)] = [:]
        try autoreleasepool {
            try context.enumerate(FetchDescriptor<Photo>(), batchSize: 512) { photo in
                let id = photo.id
                photoIDs.insert(id)
                guard let album = photo.folder?.id else { return }
                missing[PhotoAlbumMembership.identifier(photoID: id, albumID: album)] = (id, album)
            }
        }
        var orphans: [PhotoAlbumMembership] = []
        try autoreleasepool {
            try context.enumerate(FetchDescriptor<PhotoAlbumMembership>(), batchSize: 512) { membership in
                if photoIDs.contains(membership.photoID), albumIDs.contains(membership.albumID) {
                    missing.removeValue(forKey: membership.id)
                } else {
                    orphans.append(membership)
                }
            }
        }
        let removedOrphans = orphans.count
        let inserted = missing.count
        for orphan in orphans { context.delete(orphan) }
        for pair in missing.values {
            context.insert(PhotoAlbumMembership(photoID: pair.photoID, albumID: pair.albumID))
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
        in context: ModelContext,
        beforeSave: () throws -> Void = {}
    ) throws -> Int {
        var existing = Set(memberships.map(\.id))
        var inserted = 0
        for photo in photos {
            let id = PhotoAlbumMembership.identifier(photoID: photo.id, albumID: album.id)
            guard existing.insert(id).inserted else { continue }
            let membership = PhotoAlbumMembership(photoID: photo.id, albumID: album.id)
            context.insert(membership)
            memberships.append(membership)
            if photo.folder == nil {
                photo.folder = album
            }
            inserted += 1
        }
        if inserted > 0 {
            try beforeSave()
            try context.save()
        }
        return inserted
    }

    @discardableResult
    static func remove(
        _ photos: [Photo],
        from album: Folder,
        memberships: inout [PhotoAlbumMembership],
        albumsByID: [UUID: Folder],
        in context: ModelContext,
        beforeSave: () throws -> Void = {}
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
        try beforeSave()
        try context.save()
        return removed.count
    }
}
