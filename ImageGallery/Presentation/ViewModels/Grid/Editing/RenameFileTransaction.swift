//
//  RenameFileTransaction.swift
//  ImageGallery
//

import Foundation

/// Performs a file rename together with a model save, and restores every
/// completed file move when either phase fails. Kept independent from SwiftData
/// so the failure path can be tested deterministically.
@MainActor
struct RenameFileTransaction {
    struct Entry {
        let sourceURL: URL
        let destinationURL: URL
        let apply: () -> Void
        let revert: () -> Void
    }

    enum Phase: String, Equatable {
        case fileMove
        case save
    }

    struct Failure: Error {
        let phase: Phase
        let underlyingError: Error
        let rollbackErrors: [Error]
    }

    static func run(
        entries: [Entry],
        save: () throws -> Void,
        move: (URL, URL) throws -> Void = { sourceURL, destinationURL in
            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
        }
    ) -> Result<Void, Failure> {
        var completedEntries: [Entry] = []

        for entry in entries {
            do {
                try move(entry.sourceURL, entry.destinationURL)
                entry.apply()
                completedEntries.append(entry)
            } catch {
                return .failure(
                    Failure(
                        phase: .fileMove,
                        underlyingError: error,
                        rollbackErrors: restore(completedEntries, move: move)
                    )
                )
            }
        }

        do {
            try save()
            return .success(())
        } catch {
            return .failure(
                Failure(
                    phase: .save,
                    underlyingError: error,
                    rollbackErrors: restore(completedEntries, move: move)
                )
            )
        }
    }

    private static func restore(
        _ entries: [Entry],
        move: (URL, URL) throws -> Void
    ) -> [Error] {
        var errors: [Error] = []
        for entry in entries.reversed() {
            do {
                try move(entry.destinationURL, entry.sourceURL)
                entry.revert()
            } catch {
                errors.append(error)
                entry.apply()
            }
        }
        return errors
    }
}
