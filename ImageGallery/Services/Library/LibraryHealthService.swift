//
//  LibraryHealthService.swift
//  ImageGallery
//
//  Scans the library for consistency issues and repairs the safe subset.
//

import Foundation
import SwiftData

struct LibraryHealthIssue: Identifiable, Equatable, Sendable {
    let kind: LibraryHealthIssueKind
    let count: Int
    let examples: [String]

    var id: String { kind.rawValue }
}

struct LibraryHealthReport: Equatable, Sendable {
    let scannedPhotoCount: Int
    let issues: [LibraryHealthIssue]
    let completedAt: Date

    var repairableIssueCount: Int {
        issues.filter(\.kind.isRepairable).reduce(0) { $0 + $1.count }
    }
}

@MainActor
enum LibraryHealthService {
    private struct PhotoRecord: Sendable {
        let id: UUID
        let filename: String
        let fileURL: URL
        let rating: Int
    }

    private struct MetadataRecord: Sendable {
        let photoID: UUID
        let captureDateSourceRawValue: String
    }

    private struct MembershipRecord: Sendable {
        let photoID: UUID
        let albumID: UUID
    }

    private struct ScanInput: Sendable {
        let photos: [PhotoRecord]
        let albumIDs: Set<UUID>
        let metadata: [MetadataRecord]
        let memberships: [MembershipRecord]
    }

    struct RepairResult: Equatable, Sendable {
        let repairedCount: Int
    }

    static func scan(in context: ModelContext) async throws -> LibraryHealthReport {
        let photos = try context.fetch(FetchDescriptor<Photo>()).map {
            PhotoRecord(id: $0.id, filename: $0.filename, fileURL: $0.fileURL, rating: $0.rating)
        }
        let albumIDs = Set(try context.fetch(FetchDescriptor<Folder>()).map(\.id))
        let metadata = try context.fetch(FetchDescriptor<PhotoMetadata>()).map {
            MetadataRecord(photoID: $0.photoID, captureDateSourceRawValue: $0.captureDateSourceRawValue)
        }
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>()).map {
            MembershipRecord(photoID: $0.photoID, albumID: $0.albumID)
        }
        let input = ScanInput(
            photos: photos,
            albumIDs: albumIDs,
            metadata: metadata,
            memberships: memberships
        )

        return try await Task.detached(priority: .userInitiated) {
            try scan(input)
        }.value
    }

    static func repair(
        kinds: Set<LibraryHealthIssueKind>,
        in context: ModelContext,
        beforeSave: () throws -> Void = {}
    ) throws -> RepairResult {
        let repairableKinds = kinds.filter(\.isRepairable)
        guard !repairableKinds.isEmpty else { return RepairResult(repairedCount: 0) }

        do {
            let photos = try context.fetch(FetchDescriptor<Photo>())
            let photoIDs = Set(photos.map(\.id))
            let albumIDs = Set(try context.fetch(FetchDescriptor<Folder>()).map(\.id))
            var repaired = 0

            if repairableKinds.contains(.filenameMismatch) {
                for photo in photos where photo.filename != photo.fileURL.lastPathComponent {
                    try Task.checkCancellation()
                    photo.filename = photo.fileURL.lastPathComponent
                    repaired += 1
                }
            }

            if repairableKinds.contains(.invalidRating) {
                for photo in photos where !(0...5).contains(photo.rating) {
                    try Task.checkCancellation()
                    photo.rating = min(max(photo.rating, 0), 5)
                    repaired += 1
                }
            }

            if repairableKinds.contains(.orphanMetadata)
                || repairableKinds.contains(.invalidCaptureDateSource)
            {
                repaired += try repairMetadata(kinds: repairableKinds, photoIDs: photoIDs, in: context)
            }

            if repairableKinds.contains(.orphanAlbumMembership) {
                repaired += try repairMemberships(photoIDs: photoIDs, albumIDs: albumIDs, in: context)
            }

            try Task.checkCancellation()
            if repaired > 0 {
                try beforeSave()
                try context.save()
            }
            return RepairResult(repairedCount: repaired)
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func repairMetadata(
        kinds: Set<LibraryHealthIssueKind>, photoIDs: Set<UUID>, in context: ModelContext
    ) throws -> Int {
        let metadata = try context.fetch(FetchDescriptor<PhotoMetadata>())
        var repaired = 0
        for item in metadata {
            try Task.checkCancellation()
            if kinds.contains(.orphanMetadata), !photoIDs.contains(item.photoID) {
                context.delete(item)
                repaired += 1
            } else if kinds.contains(.invalidCaptureDateSource),
                PhotoCaptureDateSource(rawValue: item.captureDateSourceRawValue) == nil
            {
                item.captureDateSource = .legacyImportTime
                repaired += 1
            }
        }
        return repaired
    }

    private static func repairMemberships(
        photoIDs: Set<UUID>, albumIDs: Set<UUID>, in context: ModelContext
    ) throws -> Int {
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        var repaired = 0
        for membership in memberships
        where !photoIDs.contains(membership.photoID) || !albumIDs.contains(membership.albumID) {
            try Task.checkCancellation()
            context.delete(membership)
            repaired += 1
        }
        return repaired
    }

    nonisolated private static func scan(_ input: ScanInput) throws -> LibraryHealthReport {
        let fileManager = FileManager.default
        let photoIDs = Set(input.photos.map(\.id))
        var buckets: [LibraryHealthIssueKind: [String]] = [:]

        for (index, photo) in input.photos.enumerated() {
            if index.isMultiple(of: 64) { try Task.checkCancellation() }
            if !fileManager.fileExists(atPath: photo.fileURL.path) {
                buckets[.missingOriginal, default: []].append(photo.filename)
            }
            if photo.filename != photo.fileURL.lastPathComponent {
                buckets[.filenameMismatch, default: []].append(photo.filename)
            }
            if !(0...5).contains(photo.rating) {
                buckets[.invalidRating, default: []].append(photo.filename)
            }
        }

        for item in input.metadata {
            try Task.checkCancellation()
            if !photoIDs.contains(item.photoID) {
                buckets[.orphanMetadata, default: []].append(item.photoID.uuidString)
            } else if PhotoCaptureDateSource(rawValue: item.captureDateSourceRawValue) == nil {
                buckets[.invalidCaptureDateSource, default: []].append(item.photoID.uuidString)
            }
        }

        for membership in input.memberships {
            try Task.checkCancellation()
            if !photoIDs.contains(membership.photoID) || !input.albumIDs.contains(membership.albumID) {
                buckets[.orphanAlbumMembership, default: []].append(membership.photoID.uuidString)
            }
        }

        let issues = LibraryHealthIssueKind.allCases.compactMap { kind -> LibraryHealthIssue? in
            guard let values = buckets[kind], !values.isEmpty else { return nil }
            return LibraryHealthIssue(kind: kind, count: values.count, examples: Array(values.prefix(3)))
        }
        return LibraryHealthReport(
            scannedPhotoCount: input.photos.count,
            issues: issues,
            completedAt: .now
        )
    }
}
