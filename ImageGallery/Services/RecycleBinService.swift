//
//  RecycleBinService.swift
//  ImageGallery
//
//  Recycle bin service.
//  Soft-delete keeps files in place and marks Photo.trashedAt. Permanent
//  purge stages file deletion so SwiftData save failures can be recovered.
//

import Foundation
import SwiftData
import os

/// Handles recycle, restore, permanent purge, and retention cleanup.
@MainActor
final class RecycleBinService {
    private let storage: PhotoStorage
    private let modelContext: ModelContext
    private let onError: (Error) -> Void

    init(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext,
        onError: ((Error) -> Void)? = nil
    ) {
        self.storage = storage
        self.modelContext = modelContext
        self.onError = onError ?? { _ in }
    }

    /// Moves a photo to the recycle bin by setting trashedAt. If SwiftData save
    /// fails, rollback discards pending changes in this context.
    func recycle(_ photo: Photo) {
        photo.trashedAt = Date()
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            modelContext.rollback()
        }
    }

    /// Restores a photo from the recycle bin and rolls back pending changes if saving fails.
    func restore(_ photo: Photo) {
        photo.trashedAt = nil
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            modelContext.rollback()
        }
    }

    /// Permanently deletes a photo by staging the file, deleting the SwiftData
    /// record, then committing the staged file removal. On save failure, rollback
    /// restores the DB intent and attempts to restore the staged file.
    func purge(_ photo: Photo) {
        let originalURL = photo.fileURL
        let stagedURL: URL
        do {
            stagedURL = try storage.stageForDeletion(photoURL: originalURL)
        } catch {
            onError(error)
            return
        }
        modelContext.delete(photo)
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            modelContext.rollback()
            do {
                try storage.restoreStagedDeletion(from: stagedURL, to: originalURL)
            } catch {
                onError(error)
            }
            return
        }
        do {
            try storage.commitStagedDeletion(at: stagedURL)
        } catch {
            // The database no longer references this file. Leaving it in the
            // staging directory is safe; a later maintenance pass may retry.
            onError(error)
        }
    }

    /// Permanently deletes multiple photos.
    func purgeAll(_ photos: [Photo]) {
        for photo in photos { purge(photo) }
    }

    /// Filters photos whose trash date is older than the cutoff. MainActor matches
    /// SwiftData @Model isolation.
    static func itemsEligibleForPurge(
        among photos: [Photo], cutoffDate: Date
    ) -> [Photo] {
        photos.filter { photo in
            guard let trashedAt = photo.trashedAt else { return false }
            return trashedAt < cutoffDate
        }
    }

    /// Purges trashed photos older than retentionDays. Uses a database predicate
    /// first, with an in-memory fallback if SwiftData predicate compilation/fetch
    /// fails on this OS/toolchain.
    func purgeExpired(retentionDays: Int) {
        let now = Date()
        let cutoff = now.addingTimeInterval(-Double(retentionDays) * TimeConstants.secondsPerDay)
        // Flatten optional trashedAt in the predicate so nil values sort after the cutoff.
        let sentinelDate: Date = Date.distantFuture
        let descriptor = FetchDescriptor<Photo>(
            predicate: Foundation.Predicate<Photo> { [cutoff, sentinelDate] photo in
                PredicateExpressions.build_Comparison(
                    lhs: PredicateExpressions.build_NilCoalesce(
                        lhs: PredicateExpressions.build_KeyPath(
                            root: PredicateExpressions.build_Arg(photo),
                            keyPath: \Photo.trashedAt
                        ),
                        rhs: PredicateExpressions.build_Arg(sentinelDate)
                    ),
                    rhs: PredicateExpressions.build_Arg(cutoff),
                    op: .lessThan
                )
            },
            sortBy: [SortDescriptor(\Photo.trashedAt as KeyPath<Photo, Date?>, order: .forward)]
        )
        let eligible: [Photo]
        do {
            eligible = try modelContext.fetch(descriptor)
        } catch {
            Logger.swiftData.error("RecycleBinService.purgeExpired fetch failed, fallback in-memory: \(error.localizedDescription, privacy: .public)")
            // If the explicit predicate fails, fall back to fetching all trashed photos and
            // filtering in memory. Startup may be slower, but retention cleanup still works.
            let fallbackDescriptor = FetchDescriptor<Photo>(
                predicate: #Predicate { $0.trashedAt != nil },
                sortBy: [SortDescriptor(\.trashedAt, order: .forward)]
            )
            let allTrashed = (try? modelContext.fetch(fallbackDescriptor)) ?? []
            let fallbackEligible = allTrashed.filter { photo in
                guard let trashedAt = photo.trashedAt else { return false }
                return trashedAt < cutoff
            }
            for photo in fallbackEligible { purge(photo) }
            return
        }
        for photo in eligible { purge(photo) }
    }
}
