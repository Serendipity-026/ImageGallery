//
//  PermanentDeletionFileTransaction.swift
//  ImageGallery
//

import Foundation

/// Filesystem half of permanent deletion. It deliberately carries only value
/// snapshots, so staging, rollback, and cleanup never occupy the UI actor.
nonisolated struct PermanentDeletionFileTransaction: Sendable {
    nonisolated struct Candidate: Sendable {
        let photoID: UUID
        let originalURL: URL
    }

    nonisolated struct Record: Sendable {
        let photoID: UUID
        let originalURL: URL
        let stagedURL: URL
    }

    // Sync discipline: immutable error payload passed from background staging back to the main actor for reporting.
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
