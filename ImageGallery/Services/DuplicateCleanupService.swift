import Foundation
import SwiftData

struct DuplicateKeepRecommendation: Equatable, Sendable {
    let photoID: UUID
    let reasons: [DuplicateKeepReason]
}

enum DuplicateKeepReason: String, CaseIterable, Sendable {
    case availableOriginal
    case higherRating
    case richerMetadata
    case newerImport
}

@MainActor
enum DuplicateCleanupPolicy {
    static func recommendation(
        for photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadata],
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
        if richness == photos.map({
            metadataRichness(
                $0,
                metadata: metadataByPhotoID[$0.id],
                albumCount: albumIDsByPhotoID[$0.id]?.count ?? 0
            )
        }).max(), richness > 0 {
            reasons.append(.richerMetadata)
        }
        if keeper.importedAt == photos.map(\.importedAt).max() {
            reasons.append(.newerImport)
        }
        return DuplicateKeepRecommendation(photoID: keeper.id, reasons: Array(reasons.prefix(2)))
    }

    private static func score(
        _ photo: Photo,
        metadataByPhotoID: [UUID: PhotoMetadata],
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
        metadata: PhotoMetadata?,
        albumCount: Int
    ) -> Int {
        var value = photo.note.isEmpty ? 0 : 1
        value += photo.tags.count + albumCount
        if let metadata {
            value += [metadata.camera, metadata.lens, metadata.originalDateTimeText]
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
    ) throws -> Result {
        let context = ModelContext(container)
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let activeByHash = Dictionary(grouping: photos.filter { !$0.isInTrash && $0.fileHash != nil }) {
            $0.fileHash!
        }
        let requested = keeperByHash.sorted { $0.key < $1.key }
        var recycledCount = 0
        var mergedFieldCount = 0

        for (hash, keeperID) in requested {
            try Task.checkCancellation()
            guard let group = activeByHash[hash], group.count >= 2,
                  let keeper = group.first(where: { $0.id == keeperID }) else {
                throw ServiceError.invalidSelection
            }
            let donors = group.filter { $0.id != keeperID }
            mergedFieldCount += try merge(donors: donors, into: keeper, in: context)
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
        try beforeSave()
        try context.save()
        return Result(
            groupCount: requested.count,
            recycledCount: recycledCount,
            mergedFieldCount: mergedFieldCount
        )
    }

    private static func merge(
        donors: [Photo],
        into keeper: Photo,
        in context: ModelContext
    ) throws -> Int {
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

        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        let keeperAlbumIDs = Set(memberships.filter { $0.photoID == keeper.id }.map(\.albumID))
        let donorIDs = Set(donors.map(\.id))
        let donorAlbumIDs = Set(memberships.filter { donorIDs.contains($0.photoID) }.map(\.albumID))
        for albumID in donorAlbumIDs.subtracting(keeperAlbumIDs) {
            context.insert(PhotoAlbumMembership(photoID: keeper.id, albumID: albumID))
            merged += 1
        }

        let allMetadata = try context.fetch(FetchDescriptor<PhotoMetadata>())
        let donorMetadata = allMetadata.filter { donorIDs.contains($0.photoID) }
        if let keeperMetadata = allMetadata.first(where: { $0.photoID == keeper.id }) {
            merged += mergeMetadata(donorMetadata, into: keeperMetadata)
        } else if let source = donorMetadata.max(by: { metadataRichness($0) < metadataRichness($1) }) {
            context.insert(copyMetadata(source, photoID: keeper.id))
            merged += 1
        }
        return merged
    }

    private static func mergeMetadata(_ donors: [PhotoMetadata], into keeper: PhotoMetadata) -> Int {
        var merged = 0
        func fill<T>(_ keyPath: ReferenceWritableKeyPath<PhotoMetadata, T?>) {
            guard keeper[keyPath: keyPath] == nil,
                  let value = donors.compactMap({ $0[keyPath: keyPath] }).first else { return }
            keeper[keyPath: keyPath] = value
            merged += 1
        }
        fill(\.fileCreatedAt)
        fill(\.originalTimeZoneOffsetMinutes)
        fill(\.originalDateTimeText)
        fill(\.camera)
        fill(\.lens)
        fill(\.focalLengthMM)
        fill(\.apertureFNumber)
        fill(\.exposureSeconds)
        fill(\.iso)
        if keeper.captureDateSource == .legacyImportTime,
           let source = donors.first(where: { $0.captureDateSource != .legacyImportTime }) {
            keeper.capturedAt = source.capturedAt
            keeper.captureDateSource = source.captureDateSource
            merged += 1
        }
        if merged > 0 { keeper.updatedAt = .now }
        return merged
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
            metadata.iso == nil ? 0 : 1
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
