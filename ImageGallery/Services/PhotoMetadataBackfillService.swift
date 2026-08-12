//
//  PhotoMetadataBackfillService.swift
//  ImageGallery
//
//  Completes the data portion of the V2 -> V3 migration after SwiftData has
//  added the PhotoMetadata table. The operation is idempotent and resumable.
//

import Foundation
import SwiftData
import os

@MainActor
enum PhotoMetadataBackfillService {
    private static let logger = Logger(subsystem: Log.subsystem, category: "metadataMigration")

    /// Inserts deterministic metadata for photos created before V3.
    ///
    /// Legacy stores did not distinguish capture time from import time, so the
    /// only non-destructive migration is to retain `Photo.importedAt` as the
    /// effective date and explicitly mark its provenance as `.legacyImportTime`.
    /// Original files are not parsed during schema migration: doing so would
    /// make startup depend on file availability and sandbox permissions.
    @discardableResult
    static func backfillLegacyPhotos(in context: ModelContext) throws -> Int {
        let photoCount = try context.fetchCount(FetchDescriptor<Photo>())
        let metadataCount = try context.fetchCount(FetchDescriptor<PhotoMetadata>())
        guard photoCount != metadataCount else { return 0 }

        let photos = try context.fetch(FetchDescriptor<Photo>())
        let existing = try context.fetch(FetchDescriptor<PhotoMetadata>())
        let photoIDs = Set(photos.map(\.id))
        let existingPhotoIDs = Set(existing.map(\.photoID))
        var inserted = 0
        var deletedOrphans = 0

        for photo in photos where !existingPhotoIDs.contains(photo.id) {
            context.insert(
                PhotoMetadata(
                    photoID: photo.id,
                    capturedAt: photo.importedAt,
                    captureDateSource: .legacyImportTime
                )
            )
            inserted += 1
        }

        for record in existing where !photoIDs.contains(record.photoID) {
            context.delete(record)
            deletedOrphans += 1
        }

        guard inserted > 0 || deletedOrphans > 0 else { return 0 }
        do {
            try context.save()
            logger.info(
                "V3 metadata reconciliation completed: inserted=\(inserted, privacy: .public) removedOrphans=\(deletedOrphans, privacy: .public)"
            )
            return inserted
        } catch {
            context.rollback()
            logger.error("V3 metadata backfill failed: \(error.localizedDescription, privacy: .private)")
            throw error
        }
    }
}
