//
//  PhotoRemovalTombstones.swift
//  ImageGallery
//
//  Window-local tombstones that keep committed deletions from reappearing.
//

import Foundation
import SwiftData

/// Window-local exclusions prevent late query/relation snapshots from
/// reintroducing a committed deletion. Compare persistent IDs before reading
/// attributes of objects that may already be invalidated by SwiftData.
@MainActor
final class PhotoRemovalTombstones {
    private(set) var photoIDs = Set<UUID>()
    private var identities: [PersistentIdentifier: UUID] = [:]

    func record(_ purge: LibraryMutationPublication.Purge) {
        photoIDs.formUnion(purge.photoIDs)
        identities.merge(purge.photoIDsByModelID, uniquingKeysWith: { first, _ in first })
    }

    func filter(_ photos: [Photo]) -> [Photo] {
        photos.filter { identities[$0.persistentModelID] == nil }
    }

    func orderedIDs(in photos: [Photo]) -> [UUID] {
        photos.map { identities[$0.persistentModelID] ?? $0.id }
    }

    func filterMetadata(_ records: [PhotoMetadataSnapshot]) -> [PhotoMetadataSnapshot] {
        records.filter { !photoIDs.contains($0.photoID) }
    }

    func filterMemberships(_ records: [PhotoAlbumMembershipSnapshot]) -> [PhotoAlbumMembershipSnapshot] {
        records.filter { !photoIDs.contains($0.photoID) }
    }

    func reset() {
        photoIDs.removeAll()
        identities.removeAll()
    }
}
