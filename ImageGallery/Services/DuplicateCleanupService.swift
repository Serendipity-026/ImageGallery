//
//  DuplicateCleanupService.swift
//  ImageGallery
//
//  Duplicate keep recommendations, cleanup policy, and the cleanup transaction.
//

import Foundation
import SwiftData

struct DuplicateKeepRecommendation: Equatable, Sendable {
    let photoID: UUID
    let reasons: [DuplicateKeepReason]
}

@MainActor
enum DuplicateCleanupPolicy {
    static func recommendation(
        for photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot],
        albumIDsByPhotoID: [UUID: Set<UUID>]
    ) -> DuplicateKeepRecommendation? {
        guard !photos.isEmpty else { return nil }
        let ranked = photos.sorted {
            score($0, metadataByPhotoID: metadataByPhotoID, albumIDsByPhotoID: albumIDsByPhotoID)
                > score($1, metadataByPhotoID: metadataByPhotoID, albumIDsByPhotoID: albumIDsByPhotoID)
        }
        guard let keeper = ranked.first else { return nil }
        var reasons: [DuplicateKeepReason] = []
        if FileManager.default.fileExists(atPath: keeper.fileURL.path) {
            reasons.append(.availableOriginal)
        }
        if keeper.rating == photos.map(\.rating).max(), keeper.rating > 0 {
            reasons.append(.higherRating)
        }
        let richness = metadataRichness(
            keeper,
            metadata: metadataByPhotoID[keeper.id],
            albumCount: albumIDsByPhotoID[keeper.id]?.count ?? 0
        )
        if richness
            == photos.map({
                metadataRichness(
                    $0,
                    metadata: metadataByPhotoID[$0.id],
                    albumCount: albumIDsByPhotoID[$0.id]?.count ?? 0
                )
            }).max(), richness > 0
        {
            reasons.append(.richerMetadata)
        }
        if keeper.importedAt == photos.map(\.importedAt).max() {
            reasons.append(.newerImport)
        }
        return DuplicateKeepRecommendation(photoID: keeper.id, reasons: Array(reasons.prefix(2)))
    }

    private static func score(
        _ photo: Photo,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot],
        albumIDsByPhotoID: [UUID: Set<UUID>]
    ) -> (Int, Int, Int, Date, String) {
        (
            FileManager.default.fileExists(atPath: photo.fileURL.path) ? 1 : 0,
            photo.rating,
            metadataRichness(
                photo,
                metadata: metadataByPhotoID[photo.id],
                albumCount: albumIDsByPhotoID[photo.id]?.count ?? 0
            ),
            photo.importedAt,
            photo.id.uuidString
        )
    }

    private static func metadataRichness(
        _ photo: Photo,
        metadata: PhotoMetadataSnapshot?,
        albumCount: Int
    ) -> Int {
        var value = photo.note.isEmpty ? 0 : 1
        value += photo.tags.count + albumCount
        if let metadata {
            value +=
                [metadata.camera, metadata.lens, metadata.originalDateTimeText]
                .compactMap { $0 }.count
            value += metadata.focalLengthMM == nil ? 0 : 1
            value += metadata.apertureFNumber == nil ? 0 : 1
            value += metadata.exposureSeconds == nil ? 0 : 1
            value += metadata.iso == nil ? 0 : 1
        }
        return value
    }
}

@MainActor
enum DuplicateCleanupService {
    struct Result: Equatable, Sendable {
        let groupCount: Int
        let recycledCount: Int
        let mergedFieldCount: Int
    }

    enum ServiceError: LocalizedError {
        case invalidSelection

        var errorDescription: String? {
            "The duplicate selection is no longer valid. Scan the library again."
        }
    }

    static func clean(
        keeping keeperByHash: [String: UUID],
        in container: ModelContainer,
        beforeSave: () throws -> Void = {}
    ) async throws -> Result {
        guard !keeperByHash.isEmpty else {
            return Result(groupCount: 0, recycledCount: 0, mergedFieldCount: 0)
        }
        // Acquire away from MainActor: an already-running file mutation may
        // need time to finish. No new managed mutation can begin until release.
        guard
            await Task.detached(
                priority: .userInitiated,
                operation: {
                    LibraryBackupActivity.begin()
                }
            ).value
        else { throw ServiceError.invalidSelection }
        defer { LibraryBackupActivity.end() }
        try Task.checkCancellation()
        let snapshot = try await verifyInitialIdentities(keeperByHash: keeperByHash, in: container)
        let initialIDsByHash = snapshot.initialIDsByHash
        let identities = snapshot.identities
        try Task.checkCancellation()
        // Re-fetch after await, including new members of a requested group.
        // Do not commit a stale model graph captured before hashing.
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let photos = try context.fetch(FetchDescriptor<Photo>())
        // Imported legacy or partially repaired records can legitimately be
        // missing a hash. Exclude those records instead of force-unwrapping
        // an assumption on a destructive cleanup path.
        let activeByHash = Dictionary(
            grouping: photos.compactMap { photo -> (hash: String, photo: Photo)? in
                guard !photo.isInTrash, let hash = photo.fileHash else { return nil }
                return (hash, photo)
            },
            by: { $0.hash }
        )
        .mapValues { $0.map { $0.photo } }
        let requested = keeperByHash.sorted { $0.key < $1.key }
        let referenceCountsByPath = Dictionary(
            grouping: photos,
            by: {
                $0.fileURL.resolvingSymlinksInPath().standardizedFileURL.path
            }
        ).mapValues(\.count)
        // Build the relation indexes once for this cleanup. Fetching and
        // filtering the entire library for every duplicate group turns a
        // multi-group cleanup into O(groups × library relations).
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        let albumIDsByPhotoID = Dictionary(grouping: memberships, by: \.photoID)
            .mapValues { Set($0.map(\.albumID)) }
        let metadataByPhotoID = Dictionary(
            try context.fetch(FetchDescriptor<PhotoMetadata>()).map { ($0.photoID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var recycledCount = 0
        var mergedFieldCount = 0

        // Validate all groups before touching any models, then validate file
        // revisions again immediately before the single database commit.
        for (hash, keeperID) in requested {
            guard let group = activeByHash[hash], group.count >= 2,
                group.contains(where: { $0.id == keeperID }),
                Set(group.map(\.id)) == initialIDsByHash[hash],
                group.allSatisfy({ identities[$0.id]?.isCurrent(at: $0.fileURL) == true }),
                group.filter({ $0.id != keeperID }).allSatisfy({
                    referenceCountsByPath[$0.fileURL.resolvingSymlinksInPath().standardizedFileURL.path] == 1
                })
            else {
                throw ServiceError.invalidSelection
            }
        }

        let affected = requested.flatMap { activeByHash[$0.key] ?? [] }
        let affectedIDs = Set(affected.map(\.id))
        let publication = LibraryMutationPublication.Transaction(
            photos: affected, metadata: affected.compactMap { metadataByPhotoID[$0.id] }
        )
        do {
            for (hash, keeperID) in requested {
                try Task.checkCancellation()
                guard let group = activeByHash[hash], group.count >= 2,
                    let keeper = group.first(where: { $0.id == keeperID })
                else {
                    throw ServiceError.invalidSelection
                }
                let donors = group.filter { $0.id != keeperID }
                mergedFieldCount += merge(
                    donors: donors,
                    into: keeper,
                    albumIDsByPhotoID: albumIDsByPhotoID,
                    metadataByPhotoID: metadataByPhotoID,
                    in: context
                )
                let trashedAt = Date()
                for donor in donors {
                    donor.trashedAt = trashedAt
                    recycledCount += 1
                }
            }

            guard recycledCount > 0 else {
                return Result(groupCount: 0, recycledCount: 0, mergedFieldCount: 0)
            }
            try Task.checkCancellation()
            let publicationMetadata = try context.fetch(
                FetchDescriptor<PhotoMetadata>(
                    predicate: #Predicate { affectedIDs.contains($0.photoID) }
                ))
            try beforeSave()
            try Task.checkCancellation()
            guard identities.values.allSatisfy({ $0.isCurrent(at: $0.url) }) else {
                throw ServiceError.invalidSelection
            }
            try context.save()
            publication.publish(photos: affected, metadata: publicationMetadata, in: container)
            return Result(
                groupCount: requested.count,
                recycledCount: recycledCount,
                mergedFieldCount: mergedFieldCount
            )
        } catch {
            context.rollback()
            throw error
        }
    }

    private struct IdentitySnapshot {
        let initialIDsByHash: [String: Set<UUID>]
        let identities: [UUID: PhotoFileIdentity]
    }

    /// Reads and hashes every candidate file off the main actor before any
    /// model is touched, so validation and commit share the same snapshot.
    private static func verifyInitialIdentities(
        keeperByHash: [String: UUID],
        in container: ModelContainer
    ) async throws -> IdentitySnapshot {
        let initialContext = ModelContext(container)
        initialContext.autosaveEnabled = false
        let initialPhotos = try initialContext.fetch(FetchDescriptor<Photo>())
        let inputs = initialPhotos.compactMap { photo -> (UUID, URL, String)? in
            guard !photo.isInTrash, let hash = photo.fileHash, keeperByHash[hash] != nil else { return nil }
            return (photo.id, photo.fileURL, hash)
        }
        let initialIDsByHash = Dictionary(grouping: inputs, by: { $0.2 })
            .mapValues { Set($0.map(\.0)) }
        let verification = Task.detached(priority: .userInitiated) {
            try Dictionary(
                uniqueKeysWithValues: inputs.map { id, url, hash in
                    let identity = try PhotoFileIdentity.read(at: url, readsEXIF: false)
                    guard identity.sha256 == hash else { throw ServiceError.invalidSelection }
                    return (id, identity)
                })
        }
        let identities = try await withTaskCancellationHandler {
            try await verification.value
        } onCancel: {
            verification.cancel()
        }
        return IdentitySnapshot(initialIDsByHash: initialIDsByHash, identities: identities)
    }

    private static func merge(
        donors: [Photo],
        into keeper: Photo,
        albumIDsByPhotoID: [UUID: Set<UUID>],
        metadataByPhotoID: [UUID: PhotoMetadata],
        in context: ModelContext
    ) -> Int {
        var merged = 0
        if keeper.note.isEmpty, let note = donors.map(\.note).first(where: { !$0.isEmpty }) {
            keeper.note = note
            merged += 1
        }
        if let rating = donors.map(\.rating).max(), rating > keeper.rating {
            keeper.rating = rating
            merged += 1
        }

        var existingTagIDs = Set(keeper.tags.map(\.id))
        for tag in donors.flatMap(\.tags) where !existingTagIDs.contains(tag.id) {
            keeper.tags.append(tag)
            existingTagIDs.insert(tag.id)
            merged += 1
        }

        let keeperAlbumIDs = albumIDsByPhotoID[keeper.id] ?? []
        let donorAlbumIDs = donors.reduce(into: Set<UUID>()) { result, donor in
            result.formUnion(albumIDsByPhotoID[donor.id] ?? [])
        }
        for albumID in donorAlbumIDs.subtracting(keeperAlbumIDs) {
            context.insert(PhotoAlbumMembership(photoID: keeper.id, albumID: albumID))
            merged += 1
        }

        let donorMetadata = donors.compactMap { metadataByPhotoID[$0.id] }
        if let keeperMetadata = metadataByPhotoID[keeper.id] {
            merged += mergeMetadata(donorMetadata, into: keeperMetadata)
        } else if let source = donorMetadata.max(by: { metadataRichness($0) < metadataRichness($1) }) {
            context.insert(copyMetadata(source, photoID: keeper.id))
            merged += 1
        }
        return merged
    }

    private static func mergeMetadata(_ donors: [PhotoMetadata], into keeper: PhotoMetadata) -> Int {
        var merged = 0
        merged += fillMissing(&keeper.fileCreatedAt, \.fileCreatedAt, from: donors)
        merged += fillMissing(&keeper.originalTimeZoneOffsetMinutes, \.originalTimeZoneOffsetMinutes, from: donors)
        merged += fillMissing(&keeper.originalDateTimeText, \.originalDateTimeText, from: donors)
        merged += fillMissing(&keeper.camera, \.camera, from: donors)
        merged += fillMissing(&keeper.lens, \.lens, from: donors)
        merged += fillMissing(&keeper.focalLengthMM, \.focalLengthMM, from: donors)
        merged += fillMissing(&keeper.apertureFNumber, \.apertureFNumber, from: donors)
        merged += fillMissing(&keeper.exposureSeconds, \.exposureSeconds, from: donors)
        merged += fillMissing(&keeper.iso, \.iso, from: donors)
        if keeper.captureDateSource == .legacyImportTime,
            let source = donors.first(where: { $0.captureDateSource != .legacyImportTime })
        {
            keeper.capturedAt = source.capturedAt
            keeper.captureDateSource = source.captureDateSource
            merged += 1
        }
        if merged > 0 { keeper.updatedAt = .now }
        return merged
    }

    /// Copies the first donor value when the keeper still lacks that field.
    private static func fillMissing<T>(
        _ target: inout T?,
        _ keyPath: KeyPath<PhotoMetadata, T?>,
        from donors: [PhotoMetadata]
    ) -> Int {
        guard target == nil, let value = donors.compactMap({ $0[keyPath: keyPath] }).first else { return 0 }
        target = value
        return 1
    }

    private static func metadataRichness(_ metadata: PhotoMetadata) -> Int {
        [
            metadata.fileCreatedAt == nil ? 0 : 1,
            metadata.originalTimeZoneOffsetMinutes == nil ? 0 : 1,
            metadata.originalDateTimeText == nil ? 0 : 1,
            metadata.camera == nil ? 0 : 1,
            metadata.lens == nil ? 0 : 1,
            metadata.focalLengthMM == nil ? 0 : 1,
            metadata.apertureFNumber == nil ? 0 : 1,
            metadata.exposureSeconds == nil ? 0 : 1,
            metadata.iso == nil ? 0 : 1,
        ].reduce(0, +)
    }

    private static func copyMetadata(_ source: PhotoMetadata, photoID: UUID) -> PhotoMetadata {
        PhotoMetadata(
            photoID: photoID,
            capturedAt: source.capturedAt,
            captureDateSource: source.captureDateSource,
            fileCreatedAt: source.fileCreatedAt,
            originalTimeZoneOffsetMinutes: source.originalTimeZoneOffsetMinutes,
            originalDateTimeText: source.originalDateTimeText,
            camera: source.camera,
            lens: source.lens,
            focalLengthMM: source.focalLengthMM,
            apertureFNumber: source.apertureFNumber,
            exposureSeconds: source.exposureSeconds,
            iso: source.iso
        )
    }
}
