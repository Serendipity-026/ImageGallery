//
//  RecycleBinService+Purge.swift
//  ImageGallery
//
//  Execution phases of the permanent-deletion transaction: preflight,
//  staging, commit-time snapshot verification, row deletion, cleanup and
//  failure rollback. Each phase keeps its compensation order explicit so a
//  failed attempt never deletes files without a matching save.
//

import Foundation
import SwiftData
import os

extension RecycleBinService {
    private struct PurgePreparation {
        let context: ModelContext
        let plan: DeletionPlan
    }

    private struct PurgeFileState {
        let url: URL
        let raw: URL?
        let trash: Date?
    }

    private struct PurgeAttempt {
        let selectedIDs: Set<UUID>
        let deletionContext: ModelContext
        let photos: [Photo]
        let metadata: [PhotoMetadata]
        let memberships: [PhotoAlbumMembership]
        let container: ModelContainer
        let storage: PhotoStorage
        let expected: [UUID: PurgeFileState]
        let publication: LibraryMutationPublication.Purge
    }

    func purgeSelectedIDs(_ selectedIDs: Set<UUID>, expiredBefore cutoff: Date?) async -> PermanentDeletionTransaction
        .Success?
    {
        guard let preparation = preparePurge(selectedIDs: selectedIDs, cutoff: cutoff) else { return nil }
        let deletionContext = preparation.context
        let plan = preparation.plan
        let storedPhotos = plan.photos
        let storedMetadata = plan.metadata
        let storedMemberships = plan.memberships
        let candidates = plan.candidates

        let storage = storage
        let container = modelContext.container
        let expected = Dictionary(
            uniqueKeysWithValues: storedPhotos.map {
                ($0.id, PurgeFileState(url: $0.fileURL, raw: $0.rawFileURL, trash: $0.trashedAt))
            })
        let purgePublication = LibraryMutationPublication.Purge(
            photos: storedPhotos, metadata: storedMetadata, memberships: storedMemberships
        )
        let stagingResult = await stagePurgeFiles(
            candidates: candidates, selectedIDs: selectedIDs, storage: storage, container: container
        )
        guard let stagedTransaction = await resolveStagedTransaction(stagingResult) else { return nil }

        let attempt = PurgeAttempt(
            selectedIDs: selectedIDs, deletionContext: deletionContext,
            photos: storedPhotos, metadata: storedMetadata, memberships: storedMemberships,
            container: container, storage: storage, expected: expected, publication: purgePublication
        )
        do {
            try Task.checkCancellation()
            try beforeCommit()
            try verifyCommitPreconditions(attempt: attempt, stagedTransaction: stagedTransaction)
            try Task.checkCancellation()
            try commitDeletionRows(attempt: attempt)
            return await completePurge(attempt: attempt, stagedTransaction: stagedTransaction)
        } catch {
            // This context belongs solely to the deletion attempt. Roll back
            // before yielding so a retained context cannot later commit failed
            // deletions after their files have been restored.
            deletionContext.rollback()
            await handlePurgeSaveFailure(
                error, stagedTransaction: stagedTransaction, storage: storage, onError: onError)
            return nil
        }
    }

    /// Validates every record in an isolated context before files are staged.
    /// A rejected request must leave the original files completely untouched.
    private func preparePurge(selectedIDs: Set<UUID>, cutoff: Date?) -> PurgePreparation? {
        guard !LibraryMutationPublication.hasPendingChanges(affecting: selectedIDs, including: modelContext) else {
            reportPermanentDeletionPreflightFailure(
                PermanentDeletionError(message: Copy.Feedback.permanentDeletionUnsavedPhoto)
            )
            return nil
        }
        let deletionContext = ModelContext(modelContext.container)
        // Staging suspends this actor. Only the explicit commit below may
        // persist deletions; failed attempts must never autosave later.
        deletionContext.autosaveEnabled = false
        let plan: DeletionPlan
        do {
            guard
                let loaded = try loadDeletionPlan(
                    selectedIDs: selectedIDs, cutoff: cutoff, in: deletionContext, container: modelContext.container)
            else {
                // A restore may have completed while waiting for another window's purge.
                return nil
            }
            plan = loaded
        } catch {
            reportPermanentDeletionPreflightFailure(error)
            return nil
        }
        guard plan.photos.count == selectedIDs.count else {
            reportPermanentDeletionPreflightFailure(
                PermanentDeletionError(message: Copy.Feedback.permanentDeletionMissingPhoto)
            )
            return nil
        }
        return PurgePreparation(context: deletionContext, plan: plan)
    }

    private func stagePurgeFiles(
        candidates: [PermanentDeletionFileTransaction.Candidate],
        selectedIDs: Set<UUID>,
        storage: PhotoStorage,
        container: ModelContainer
    ) async -> Result<PermanentDeletionFileTransaction, Error> {
        await Task.detached(priority: .userInitiated) {
            do {
                let unshared = try await LibraryFileScan.shared.read {
                    try Self.unsharedCandidates(candidates, excluding: selectedIDs, in: container)
                }
                return Result {
                    try PermanentDeletionFileTransaction.stage(candidates: unshared, storage: storage)
                }
            } catch {
                return .failure(error)
            }
        }.value
    }

    private func resolveStagedTransaction(
        _ result: Result<PermanentDeletionFileTransaction, Error>
    ) async -> PermanentDeletionFileTransaction? {
        switch result {
        case .success(let transaction):
            return transaction
        case .failure(let error as PermanentDeletionFileTransaction.StageFailure):
            await reportStagingFailure(error)
            return nil
        case .failure(let error):
            reportPermanentDeletionPreflightFailure(error)
            return nil
        }
    }

    private func reportStagingFailure(_ error: PermanentDeletionFileTransaction.StageFailure) async {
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
            await discardStagingJournal(journal)
        }
    }

    private func discardStagingJournal(_ journal: FileOperationRecoveryJournal) async {
        await Task.detached(priority: .utility) {
            do {
                try journal.complete()
            } catch {
                // The journal stays on disk, so startup recovery keeps
                // the operation visible instead of losing this failure.
                Logger.swiftData.fault(
                    "Failed to delete the recovery journal after undoing staging; startup recovery will handle it: \(error.localizedDescription, privacy: .private)"
                )
            }
        }.value
    }

    private func verifyCommitPreconditions(
        attempt: PurgeAttempt,
        stagedTransaction: PermanentDeletionFileTransaction
    ) throws {
        // New drafts may have appeared while staging suspended the actor.
        // Restore this attempt's files rather than discarding those edits.
        guard !LibraryMutationPublication.hasPendingChanges(affecting: attempt.selectedIDs, including: modelContext)
        else {
            throw PermanentDeletionError(message: Copy.Feedback.permanentDeletionUnsavedPhoto)
        }
        // Staging yielded the actor. Re-read through a fresh context: an
        // existing writer may have relinked a selected row or introduced
        // another reference while files were being moved. Restore files
        // rather than deleting records against that obsolete snapshot.
        try verifyCurrentSnapshot(
            selectedIDs: attempt.selectedIDs,
            expected: attempt.expected,
            stagedTransaction: stagedTransaction,
            container: attempt.container
        )
    }

    private func verifyCurrentSnapshot(
        selectedIDs: Set<UUID>,
        expected: [UUID: PurgeFileState],
        stagedTransaction: PermanentDeletionFileTransaction,
        container: ModelContainer
    ) throws {
        let currentContext = ModelContext(container)
        var descriptor = FetchDescriptor<Photo>()
        descriptor.propertiesToFetch = [\Photo.id, \Photo.fileURL, \Photo.rawFileURL, \Photo.trashedAt]
        let currentPhotos = try currentContext.fetch(descriptor)
        let currentSelected = currentPhotos.filter { selectedIDs.contains($0.id) }
        let stagedPaths = Set(stagedTransaction.records.map { PhotoFileReferenceIndex.path(for: $0.originalURL) })
        guard currentSelected.count == selectedIDs.count,
            currentSelected.allSatisfy({ photo in
                guard let original = expected[photo.id] else { return false }
                return original.url == photo.fileURL && original.raw == photo.rawFileURL
                    && original.trash == photo.trashedAt
            }),
            !currentPhotos.contains(where: { photo in
                guard !selectedIDs.contains(photo.id), !stagedPaths.isEmpty else { return false }
                if stagedPaths.contains(PhotoFileReferenceIndex.path(for: photo.fileURL)) { return true }
                return photo.rawFileURL.map { stagedPaths.contains(PhotoFileReferenceIndex.path(for: $0)) } ?? false
            })
        else {
            throw PermanentDeletionError(message: Copy.Feedback.permanentDeletionUnsavedPhoto)
        }
    }

    private func commitDeletionRows(attempt: PurgeAttempt) throws {
        // The filesystem work has already completed in the background.
        // Keep this actor-bound phase to the selected rows and one save.
        for storedPhoto in attempt.photos {
            attempt.deletionContext.delete(storedPhoto)
        }
        for metadata in attempt.metadata {
            attempt.deletionContext.delete(metadata)
        }
        // Memberships use UUID keys, not a cascading Photo relationship.
        for membership in attempt.memberships {
            attempt.deletionContext.delete(membership)
        }
        try save(attempt.deletionContext)
    }

    private func completePurge(
        attempt: PurgeAttempt,
        stagedTransaction: PermanentDeletionFileTransaction
    ) async -> PermanentDeletionTransaction.Success {
        // Invalidate related histories before file cleanup can suspend us.
        // Failed saves must leave every window's history untouched.
        LibraryMutationPublication.publishPurge(attempt.publication, in: attempt.container)

        let versionCleanupErrors = OriginalEditRetention.releaseAfterPurge(
            photoIDs: attempt.selectedIDs, storage: attempt.storage, container: attempt.container
        )
        for error in versionCleanupErrors {
            Logger.swiftData.error(
                "Permanent deletion version cleanup deferred: \(error.localizedDescription, privacy: .private)")
            onError(error)
        }

        let storage = attempt.storage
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
            await finishCleanupJournal(stagedTransaction)
        }
        return PermanentDeletionTransaction.Success(
            deletedCount: attempt.selectedIDs.count,
            cleanupErrors: cleanupErrors + versionCleanupErrors
        )
    }

    private func finishCleanupJournal(_ stagedTransaction: PermanentDeletionFileTransaction) async {
        await Task.detached(priority: .utility) {
            do {
                try stagedTransaction.completeJournal()
            } catch {
                Logger.swiftData.fault(
                    "Failed to delete the recovery journal after permanent deletion completed; startup recovery will handle it: \(error.localizedDescription, privacy: .private)"
                )
            }
        }.value
    }

    // Resolve aliases off the UI actor. Only retain paths being considered
    // for deletion, never an index of every surviving file in the library.
    private nonisolated static func unsharedCandidates(
        _ candidates: [PermanentDeletionFileTransaction.Candidate],
        excluding selectedIDs: Set<UUID>,
        in container: ModelContainer
    ) throws -> [PermanentDeletionFileTransaction.Candidate] {
        let context = ModelContext(container)
        var descriptor = FetchDescriptor<Photo>()
        descriptor.propertiesToFetch = [\Photo.id, \Photo.fileURL, \Photo.rawFileURL]
        let paths = candidates.map { PhotoFileReferenceIndex.path(for: $0.originalURL) }
        var remaining = Set(paths)
        try context.enumerate(descriptor, batchSize: 512) { photo in
            guard !remaining.isEmpty, !selectedIDs.contains(photo.id) else { return }
            autoreleasepool {
                _ = remaining.remove(PhotoFileReferenceIndex.path(for: photo.fileURL))
                if let raw = photo.rawFileURL { remaining.remove(PhotoFileReferenceIndex.path(for: raw)) }
            }
        }
        return zip(candidates, paths).compactMap { remaining.contains($1) ? $0 : nil }
    }
}
