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
    private let save: (ModelContext) throws -> Void

    init(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext,
        onError: ((Error) -> Void)? = nil,
        save: ((ModelContext) throws -> Void)? = nil
    ) {
        self.storage = storage
        self.modelContext = modelContext
        self.onError = onError ?? { _ in }
        self.save = save ?? { try $0.save() }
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
    func purgeAll(_ photos: [Photo]) async -> PermanentDeletionTransaction.Success? {
        guard !photos.isEmpty else {
            return PermanentDeletionTransaction.Success(deletedCount: 0, cleanupErrors: [])
        }
        let selectedIDs = Set(photos.map(\.id))
        let pendingSelectedPhotos = modelContext.insertedModelsArray
            .compactMap { $0 as? Photo }
            + modelContext.changedModelsArray.compactMap { $0 as? Photo }
            + modelContext.deletedModelsArray.compactMap { $0 as? Photo }
        guard !pendingSelectedPhotos.contains(where: { selectedIDs.contains($0.id) }) else {
            reportPermanentDeletionPreflightFailure(
                PermanentDeletionError(message: Copy.permanentDeletionUnsavedPhoto)
            )
            return nil
        }

        // Validate every record in an isolated context before files are staged.
        // A rejected request must leave the original files completely untouched.
        let deletionContext = ModelContext(modelContext.container)
        let storedPhotos: [Photo]
        let storedMetadata: [PhotoMetadata]
        do {
            let selectedPhotoIDs = Array(selectedIDs)
            storedPhotos = try deletionContext.fetch(FetchDescriptor<Photo>(
                predicate: #Predicate { selectedPhotoIDs.contains($0.id) }
            ))
            if modelContext.container.schema.entities.contains(where: { $0.name == "PhotoMetadata" }) {
                storedMetadata = try deletionContext.fetch(FetchDescriptor<PhotoMetadata>(
                    predicate: #Predicate { selectedPhotoIDs.contains($0.photoID) }
                ))
            } else {
                // Compatibility for focused legacy-schema tests and V1/V2 tools.
                storedMetadata = []
            }
        } catch {
            reportPermanentDeletionPreflightFailure(error)
            return nil
        }
        guard storedPhotos.count == selectedIDs.count else {
            reportPermanentDeletionPreflightFailure(
                PermanentDeletionError(message: Copy.permanentDeletionMissingPhoto)
            )
            return nil
        }

        let storage = storage
        let candidates = storedPhotos.map {
            PermanentDeletionFileTransaction.Candidate(photoID: $0.id, originalURL: $0.fileURL)
        }
        let stagingResult = await Task.detached(priority: .userInitiated) {
            Result {
                try PermanentDeletionFileTransaction.stage(candidates: candidates, storage: storage)
            }
        }.value

        let stagedTransaction: PermanentDeletionFileTransaction
        switch stagingResult {
        case let .success(transaction):
            stagedTransaction = transaction
        case let .failure(error as PermanentDeletionFileTransaction.StageFailure):
            Logger.swiftData.error(
                "Permanent deletion transaction failed during staging: \(error.underlyingError.localizedDescription, privacy: .private)"
            )
            onError(error.underlyingError)
            for recoveryError in error.recoveryErrors {
                Logger.swiftData.fault(
                    "Permanent deletion recovery failed; staged file requires recovery: \(recoveryError.localizedDescription, privacy: .private)"
                )
                onError(recoveryError)
            }
            if error.recoveryErrors.isEmpty, let journal = error.journal {
                await Task.detached(priority: .utility) { try? journal.complete() }.value
            }
            return nil
        case let .failure(error):
            reportPermanentDeletionPreflightFailure(error)
            return nil
        }

        do {
            // The filesystem work has already completed in the background.
            // Keep this actor-bound phase to the selected rows and one save.
            for storedPhoto in storedPhotos {
                deletionContext.delete(storedPhoto)
            }
            for metadata in storedMetadata {
                deletionContext.delete(metadata)
            }
            try save(deletionContext)

            let cleanupErrors = await Task.detached(priority: .utility) {
                stagedTransaction.commitFiles(storage: storage)
            }.value
            for cleanupError in cleanupErrors {
                Logger.swiftData.error(
                    "Permanent deletion cleanup failed; staged file retained: \(cleanupError.localizedDescription, privacy: .private)"
                )
                onError(cleanupError)
            }
            if cleanupErrors.isEmpty {
                await Task.detached(priority: .utility) { try? stagedTransaction.completeJournal() }.value
            }
            return PermanentDeletionTransaction.Success(
                deletedCount: stagedTransaction.count,
                cleanupErrors: cleanupErrors
            )
        } catch {
            let recoveryErrors = await Task.detached(priority: .userInitiated) {
                stagedTransaction.restoreFiles(storage: storage)
            }.value
            Logger.swiftData.error(
                "Permanent deletion transaction failed during save: \(error.localizedDescription, privacy: .private)"
            )
            onError(error)
            for recoveryError in recoveryErrors {
                Logger.swiftData.fault(
                    "Permanent deletion recovery failed; staged file requires recovery: \(recoveryError.localizedDescription, privacy: .private)"
                )
                onError(recoveryError)
            }
            if recoveryErrors.isEmpty {
                await Task.detached(priority: .utility) { try? stagedTransaction.completeJournal() }.value
            }
            return nil
        }
    }

    private func reportPermanentDeletionPreflightFailure(_ error: Error) {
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
    func purgeExpired(retentionDays: Int) async {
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
            Logger.swiftData.error("RecycleBinService.purgeExpired fetch failed, fallback in-memory: \(error.localizedDescription, privacy: .private)")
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
            _ = await purgeAll(fallbackEligible)
            return
        }
        _ = await purgeAll(eligible)
    }
}

/// Filesystem half of permanent deletion. It deliberately carries only value
/// snapshots, so staging, rollback, and cleanup never occupy the UI actor.
nonisolated private struct PermanentDeletionFileTransaction: Sendable {
    nonisolated struct Candidate: Sendable {
        let photoID: UUID
        let originalURL: URL
    }

    nonisolated struct Record: Sendable {
        let photoID: UUID
        let originalURL: URL
        let stagedURL: URL
    }

    nonisolated struct StageFailure: Error, @unchecked Sendable {
        let underlyingError: Error
        let recoveryErrors: [Error]
        let journal: FileOperationRecoveryJournal?
    }

    let records: [Record]
    let journal: FileOperationRecoveryJournal

    var count: Int { records.count }

    nonisolated static func stage(
        candidates: [Candidate],
        storage: PhotoStorage
    ) throws -> PermanentDeletionFileTransaction {
        let records = try candidates.map { candidate in
            Record(
                photoID: candidate.photoID,
                originalURL: candidate.originalURL,
                stagedURL: try storage.makeDeletionStagingDestination(for: candidate.originalURL)
            )
        }
        let journal = try FileOperationRecoveryJournal.permanentDeletion(
            storage: storage,
            entries: records.map {
                .init(photoID: $0.photoID, originalURL: $0.originalURL, stagedURL: $0.stagedURL)
            }
        )
        var stagedRecords: [Record] = []
        do {
            for record in records {
                _ = try storage.stageForDeletion(photoURL: record.originalURL, to: record.stagedURL)
                stagedRecords.append(record)
            }
        } catch {
            throw StageFailure(
                underlyingError: error,
                recoveryErrors: restore(stagedRecords, storage: storage),
                journal: journal
            )
        }
        return PermanentDeletionFileTransaction(records: records, journal: journal)
    }

    nonisolated func restoreFiles(storage: PhotoStorage) -> [Error] {
        Self.restore(records, storage: storage)
    }

    nonisolated func commitFiles(storage: PhotoStorage) -> [Error] {
        var errors: [Error] = []
        for record in records {
            do {
                try storage.commitStagedDeletion(at: record.stagedURL)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }

    nonisolated func completeJournal() throws {
        try journal.complete()
    }

    nonisolated private static func restore(_ records: [Record], storage: PhotoStorage) -> [Error] {
        var errors: [Error] = []
        for record in records.reversed() {
            do {
                try storage.restoreStagedDeletion(from: record.stagedURL, to: record.originalURL)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }
}

/// Applies a batch metadata change and compensates only entries owned by that
/// batch when persistence fails. Keeping it independent from SwiftData makes
/// the failure boundary deterministic in tests.
@MainActor
struct RecycleBinMetadataTransaction {
    struct Entry {
        let apply: () -> Void
        let restore: () -> Void
    }

    static func run(entries: [Entry], save: () -> Bool) -> Bool {
        for entry in entries {
            entry.apply()
        }
        guard save() else {
            for entry in entries.reversed() {
                entry.restore()
            }
            return false
        }
        return true
    }
}

/// A compensating transaction for permanent deletion. File operations are
/// coordinated here; the caller supplies the record transaction so SwiftData
/// can roll back only the deletion batch without touching pre-existing edits.
@MainActor
struct PermanentDeletionTransaction {
    struct Entry {
        let stageFile: () throws -> URL
        let restoreFile: (URL) throws -> Void
        let commitFile: (URL) throws -> Void
    }

    enum Phase: String, Equatable {
        case staging
        case save
    }

    struct Failure: Error {
        let phase: Phase
        let underlyingError: Error
        let recoveryErrors: [Error]
    }

    struct Success {
        let deletedCount: Int
        let cleanupErrors: [Error]
    }

    static func run(
        entries: [Entry],
        save: () throws -> Void,
        restoreRecords: (() -> Void)? = nil
    ) throws -> Success {
        var stagedEntries: [(entry: Entry, stagedURL: URL)] = []

        for entry in entries {
            do {
                stagedEntries.append((entry, try entry.stageFile()))
            } catch {
                throw Failure(
                    phase: .staging,
                    underlyingError: error,
                    recoveryErrors: restoreFiles(stagedEntries)
                )
            }
        }

        do {
            try save()
        } catch {
            restoreRecords?()
            throw Failure(
                phase: .save,
                underlyingError: error,
                recoveryErrors: restoreFiles(stagedEntries)
            )
        }

        var cleanupErrors: [Error] = []
        for staged in stagedEntries {
            do {
                try staged.entry.commitFile(staged.stagedURL)
            } catch {
                cleanupErrors.append(error)
            }
        }
        return Success(deletedCount: stagedEntries.count, cleanupErrors: cleanupErrors)
    }

    private static func restoreFiles(_ stagedEntries: [(entry: Entry, stagedURL: URL)]) -> [Error] {
        var errors: [Error] = []
        for staged in stagedEntries.reversed() {
            do {
                try staged.entry.restoreFile(staged.stagedURL)
            } catch {
                errors.append(error)
            }
        }
        return errors
    }
}

/// The presentation layer creates the localized message on the main actor;
/// this error is then safe to carry through nonisolated transaction code.
nonisolated private struct PermanentDeletionError: LocalizedError, Sendable {
    let message: String

    nonisolated var errorDescription: String? { message }
}
