//
//  PermanentDeletionTransaction.swift
//  ImageGallery
//

import Foundation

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
