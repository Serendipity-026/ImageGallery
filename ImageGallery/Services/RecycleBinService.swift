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
    private let beforeCommit: () throws -> Void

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
    func purgeAll(_ photos: [Photo]) async -> PermanentDeletionTransaction.Success? {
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
        return await purgeSelectedIDs(selectedIDs)
    }

    private func purgeSelectedIDs(_ selectedIDs: Set<UUID>) async -> PermanentDeletionTransaction.Success? {
        guard !LibraryMutationPublication.hasPendingChanges(affecting: selectedIDs, including: modelContext) else {
            reportPermanentDeletionPreflightFailure(
                PermanentDeletionError(message: Copy.permanentDeletionUnsavedPhoto)
            )
            return nil
        }

        // Validate every record in an isolated context before files are staged.
        // A rejected request must leave the original files completely untouched.
        let deletionContext = ModelContext(modelContext.container)
        // Staging suspends this actor. Only the explicit commit below may
        // persist deletions; failed attempts must never autosave later.
        deletionContext.autosaveEnabled = false
        let storedPhotos: [Photo]
        let storedMetadata: [PhotoMetadata]
        let storedMemberships: [PhotoAlbumMembership]
        let candidates: [PermanentDeletionFileTransaction.Candidate]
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
            if modelContext.container.schema.entities.contains(where: { $0.name == "PhotoAlbumMembership" }) {
                storedMemberships = try deletionContext.fetch(FetchDescriptor<PhotoAlbumMembership>(
                    predicate: #Predicate { selectedPhotoIDs.contains($0.photoID) }
                ))
            } else {
                storedMemberships = []
            }
            // Several records can reference one managed original (including
            // path aliases). Only stage files with no surviving record, once.
            // A RAW-paired photo also owns its archived RAW; both are staged.
            let allPhotos = try deletionContext.fetch(FetchDescriptor<Photo>())
            let survivingPaths = Set(allPhotos.filter { !selectedIDs.contains($0.id) }
                .flatMap { photo in
                    var paths = [PhotoFileReferenceIndex.path(for: photo.fileURL)]
                    if let rawURL = photo.rawFileURL {
                        paths.append(PhotoFileReferenceIndex.path(for: rawURL))
                    }
                    return paths
                })
            var stagedPaths = Set<String>()
            candidates = storedPhotos.flatMap { photo in
                var photoCandidates: [PermanentDeletionFileTransaction.Candidate] = []
                let managedFileURLs = [photo.fileURL] + (photo.rawFileURL.map { [$0] } ?? [])
                for fileURL in managedFileURLs {
                    let path = PhotoFileReferenceIndex.path(for: fileURL)
                    guard !survivingPaths.contains(path), stagedPaths.insert(path).inserted else { continue }
                    photoCandidates.append(
                        PermanentDeletionFileTransaction.Candidate(photoID: photo.id, originalURL: fileURL)
                    )
                }
                return photoCandidates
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
        let expectedURLs = Dictionary(uniqueKeysWithValues: storedPhotos.map { ($0.id, $0.fileURL) })
        let purgePublication = LibraryMutationPublication.Purge(
            photos: storedPhotos, metadata: storedMetadata, memberships: storedMemberships
        )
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
                await Task.detached(priority: .utility) {
                    do {
                        try journal.complete()
                    } catch {
                        // The journal stays on disk, so startup recovery keeps
                        // the operation visible instead of losing this failure.
                        Logger.swiftData.fault(
                            "撤销暂存后恢复日志删除失败，已留给启动恢复处理: \(error.localizedDescription, privacy: .private)"
                        )
                    }
                }.value
            }
            return nil
        case let .failure(error):
            reportPermanentDeletionPreflightFailure(error)
            return nil
        }

        do {
            try Task.checkCancellation()
            try beforeCommit()
            // New drafts may have appeared while staging suspended the actor.
            // Restore this attempt's files rather than discarding those edits.
            guard !LibraryMutationPublication.hasPendingChanges(affecting: selectedIDs, including: modelContext) else {
                throw PermanentDeletionError(message: Copy.permanentDeletionUnsavedPhoto)
            }
            // Staging yielded the actor. Re-read through a fresh context: an
            // existing writer may have relinked a selected row or introduced
            // another reference while files were being moved. Restore files
            // rather than deleting records against that obsolete snapshot.
            let currentPhotos = try ModelContext(modelContext.container).fetch(FetchDescriptor<Photo>())
            let currentSelected = currentPhotos.filter { selectedIDs.contains($0.id) }
            let stagedPaths = Set(candidates.map { PhotoFileReferenceIndex.path(for: $0.originalURL) })
            guard currentSelected.count == selectedIDs.count,
                  currentSelected.allSatisfy({ expectedURLs[$0.id] == $0.fileURL }),
                  !currentPhotos.contains(where: {
                      !selectedIDs.contains($0.id) && stagedPaths.contains(PhotoFileReferenceIndex.path(for: $0.fileURL))
                  }) else {
                throw PermanentDeletionError(message: Copy.permanentDeletionUnsavedPhoto)
            }
            // The filesystem work has already completed in the background.
            // Keep this actor-bound phase to the selected rows and one save.
            try Task.checkCancellation()
            for storedPhoto in storedPhotos {
                deletionContext.delete(storedPhoto)
            }
            for metadata in storedMetadata {
                deletionContext.delete(metadata)
            }
            // Memberships use UUID keys, not a cascading Photo relationship.
            for membership in storedMemberships {
                deletionContext.delete(membership)
            }
            try save(deletionContext)

            // Invalidate related histories before file cleanup can suspend us.
            // Failed saves must leave every window's history untouched.
            LibraryMutationPublication.publishPurge(purgePublication, in: modelContext.container)

            let versionCleanupErrors = OriginalEditRetention.releaseAfterPurge(
                photoIDs: selectedIDs, storage: storage, container: modelContext.container
            )
            for error in versionCleanupErrors {
                Logger.swiftData.error("Permanent deletion version cleanup deferred: \(error.localizedDescription, privacy: .private)")
                onError(error)
            }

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
                await Task.detached(priority: .utility) {
                    do {
                        try stagedTransaction.completeJournal()
                    } catch {
                        Logger.swiftData.fault(
                            "永久删除完成后恢复日志删除失败，已留给启动恢复处理: \(error.localizedDescription, privacy: .private)"
                        )
                    }
                }.value
            }
            return PermanentDeletionTransaction.Success(
                deletedCount: selectedIDs.count,
                cleanupErrors: cleanupErrors + versionCleanupErrors
            )
        } catch {
            // This context belongs solely to the deletion attempt. Roll back
            // before yielding so a retained context cannot later commit failed
            // deletions after their files have been restored.
            deletionContext.rollback()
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
                await Task.detached(priority: .utility) {
                    do {
                        try stagedTransaction.completeJournal()
                    } catch {
                        Logger.swiftData.fault(
                            "永久删除失败回滚后恢复日志删除失败，已留给启动恢复处理: \(error.localizedDescription, privacy: .private)"
                        )
                    }
                }.value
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
    let journal: FileOperationRecoveryJournal?

    nonisolated static func stage(
        candidates: [Candidate],
        storage: PhotoStorage
    ) throws -> PermanentDeletionFileTransaction {
        // All selected originals may still belong to surviving rows. The
        // database-only deletion needs no empty recovery journal.
        guard !candidates.isEmpty else {
            return PermanentDeletionFileTransaction(records: [], journal: nil)
        }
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
        try journal?.complete()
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

/// FIFO ownership for one live library container. Waiting does not block the
/// main thread; cancelled requests acquire and immediately release their turn.
/// The waiting service keeps its container alive, preventing identity reuse.
@MainActor
private enum PermanentDeletionQueue {
    private static var waiters: [ObjectIdentifier: [CheckedContinuation<Void, Never>]] = [:]

    static func acquire(_ containerID: ObjectIdentifier) async {
        if waiters[containerID] == nil {
            waiters[containerID] = []
            return
        }
        await withCheckedContinuation { continuation in
            waiters[containerID, default: []].append(continuation)
        }
    }

    static func release(_ containerID: ObjectIdentifier) {
        guard var pending = waiters[containerID] else { return }
        if pending.isEmpty {
            waiters.removeValue(forKey: containerID)
        } else {
            let next = pending.removeFirst()
            waiters[containerID] = pending
            next.resume()
        }
    }
}

/// The presentation layer creates the localized message on the main actor;
/// this error is then safe to carry through nonisolated transaction code.
nonisolated private struct PermanentDeletionError: LocalizedError, Sendable {
    let message: String

    nonisolated var errorDescription: String? { message }
}
