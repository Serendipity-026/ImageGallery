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
    let storage: PhotoStorage
    let modelContext: ModelContext
    let onError: (Error) -> Void
    let save: (ModelContext) throws -> Void
    let beforeCommit: () throws -> Void

    init(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext,
        onError: ((Error) -> Void)? = nil,
        save: ((ModelContext) throws -> Void)? = nil,
        beforeCommit: @escaping () throws -> Void = {}
    ) {
        self.storage = storage
        self.modelContext = modelContext
        self.onError = onError ?? { _ in }
        self.save = save ?? { try $0.save() }
        self.beforeCommit = beforeCommit
    }

    /// Moves photos to the recycle bin in one SwiftData transaction.
    /// A failed save restores this batch's original metadata, so batch delete
    /// cannot leave only part of the selected set in the recycle bin.
    @discardableResult
    func recycle(_ photos: [Photo]) -> Bool {
        guard !photos.isEmpty else { return false }
        let trashedAt = Date()
        return applyTrashState(photos, trashedAt: trashedAt)
    }

    /// Restores photos from the recycle bin in one SwiftData transaction.
    @discardableResult
    func restore(_ photos: [Photo]) -> Bool {
        guard !photos.isEmpty else { return false }
        return applyTrashState(photos, trashedAt: nil)
    }

    @discardableResult
    func recycle(_ photo: Photo) -> Bool {
        recycle([photo])
    }

    @discardableResult
    func restore(_ photo: Photo) -> Bool {
        restore([photo])
    }

    /// Restores only this operation's in-memory changes if persistence fails.
    /// `ModelContext.rollback()` is deliberately avoided here because this
    /// service shares the context with other editors; a context-wide rollback
    /// would silently discard unrelated pending metadata changes.
    private func applyTrashState(_ photos: [Photo], trashedAt: Date?) -> Bool {
        let entries = photos.map { photo in
            let previousTrashedAt = photo.trashedAt
            return RecycleBinMetadataTransaction.Entry(
                apply: { photo.trashedAt = trashedAt },
                restore: { photo.trashedAt = previousTrashedAt }
            )
        }
        return RecycleBinMetadataTransaction.run(
            entries: entries,
            save: { modelContext.saveWithLog(onError: onError) }
        )
    }

    /// Permanently deletes one photo using the same batch transaction as
    /// empty-trash, preserving its result for callers that need feedback.
    @discardableResult
    func purge(_ photo: Photo) async -> PermanentDeletionTransaction.Success? {
        await purgeAll([photo])
    }

    /// Permanently deletes a group atomically across file staging and SwiftData.
    /// All files are staged before any record is deleted; a staging or save
    /// failure restores only this group's state. Cleanup failures are safe:
    /// database records are gone while the staged files remain available for
    /// a later retry or manual recovery.
    @discardableResult
    func purgeAll(_ photos: [Photo], expiredBefore cutoff: Date? = nil) async -> PermanentDeletionTransaction.Success? {
        guard !photos.isEmpty else {
            return PermanentDeletionTransaction.Success(deletedCount: 0, cleanupErrors: [])
        }
        let selectedIDs = Set(photos.map(\.id))
        // Hold ownership across every suspension, not just the actor-bound
        // save. Two windows must not both treat the other's shared-file row
        // as a surviving reference and then leave an unreferenced original.
        let containerID = ObjectIdentifier(modelContext.container)
        await PermanentDeletionQueue.acquire(containerID)
        defer { PermanentDeletionQueue.release(containerID) }
        guard !Task.isCancelled else { return nil }
        return await purgeSelectedIDs(selectedIDs, expiredBefore: cutoff)
    }

    func reportPermanentDeletionPreflightFailure(_ error: Error) {
        Logger.swiftData.error(
            "Permanent deletion preflight failed: \(error.localizedDescription, privacy: .private)"
        )
        onError(error)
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
    @discardableResult
    func purgeExpired(retentionDays: Int) async -> Int {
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
            sortBy: [SortDescriptor<Photo>(\Photo.trashedAt, order: .forward)]
        )
        let eligible: [Photo]
        do {
            eligible = try modelContext.fetch(descriptor)
        } catch {
            Logger.swiftData.error(
                "RecycleBinService.purgeExpired fetch failed, fallback in-memory: \(error.localizedDescription, privacy: .private)"
            )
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
            return await purgeAll(fallbackEligible, expiredBefore: cutoff)?.deletedCount ?? 0
        }
        return await purgeAll(eligible, expiredBefore: cutoff)?.deletedCount ?? 0
    }
}
