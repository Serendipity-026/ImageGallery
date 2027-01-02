//
//  FileOperationRecoveryJournal.swift
//  ImageGallery
//
//  Durable recovery records for filesystem operations that must stay aligned
//  with SwiftData. Recovery is intentionally conservative: an ambiguous record
//  is retained instead of guessing which user file may be moved or removed.
//

import Foundation
import SwiftData
import os

/// Journal writes and completion are filesystem-only, so permanent-deletion
/// staging can safely run away from the UI actor. Recovery itself remains on
/// the main actor because it inspects SwiftData models.
// Sync discipline: journalURL is immutable after init; each instance only performs atomic file writes/deletes, with no shared in-memory mutable state.
nonisolated final class FileOperationRecoveryJournal: @unchecked Sendable {
    nonisolated struct RecoveryResult: Sendable, Equatable {
        let recoveredOperations: Int
        let retainedOperations: Int
        /// The journal directory exists but could not be listed, so an
        /// unresolved operation may be hidden from this run's recovery.
        let journalDirectoryUnreadable: Bool

        init(recoveredOperations: Int, retainedOperations: Int, journalDirectoryUnreadable: Bool = false) {
            self.recoveredOperations = recoveredOperations
            self.retainedOperations = retainedOperations
            self.journalDirectoryUnreadable = journalDirectoryUnreadable
        }
    }

    nonisolated struct RenameEntry: Sendable {
        let photoID: UUID
        let sourceURL: URL
        let destinationURL: URL
    }

    nonisolated struct PermanentDeletionEntry: Sendable {
        let photoID: UUID
        let originalURL: URL
        let stagedURL: URL
    }

    nonisolated private enum Operation: String, Codable {
        case rename
        case permanentDeletion
    }

    nonisolated private struct Entry: Codable {
        let photoID: UUID
        let sourcePath: String
        let destinationPath: String
    }

    nonisolated private struct Record: Codable {
        let version: Int
        let operationID: UUID
        let operation: Operation
        let createdAt: Date
        let entries: [Entry]
    }

    nonisolated private static let directoryName = "FileOperations"
    private let journalURL: URL

    nonisolated private init(record: Record, storage: PhotoStorage) throws {
        let directory = Self.journalDirectory(for: storage)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        journalURL = directory.appendingPathComponent("\(record.operationID.uuidString).json")
        try Self.write(record, to: journalURL)
    }

    nonisolated static func rename(storage: PhotoStorage = .shared, entries: [RenameEntry]) throws
        -> FileOperationRecoveryJournal
    {
        let encodedEntries = try entries.map { entry -> Entry in
            guard storage.isManagedPhotoFile(entry.sourceURL),
                storage.isManagedPhotoDestination(entry.destinationURL)
            else {
                throw FileOperationRecoveryJournalError.invalidRenamePath(entry.sourceURL, entry.destinationURL)
            }
            return Entry(
                photoID: entry.photoID,
                sourcePath: entry.sourceURL.standardizedFileURL.path,
                destinationPath: entry.destinationURL.standardizedFileURL.path
            )
        }
        return try FileOperationRecoveryJournal(
            record: Record(
                version: 1, operationID: UUID(), operation: .rename, createdAt: Date(), entries: encodedEntries
            ), storage: storage)
    }

    nonisolated static func permanentDeletion(
        storage: PhotoStorage = .shared,
        entries: [PermanentDeletionEntry]
    ) throws -> FileOperationRecoveryJournal {
        let encodedEntries = try entries.map { entry -> Entry in
            guard storage.isManagedPhotoFile(entry.originalURL),
                storage.isDeletionStagingDestination(entry.stagedURL)
            else {
                throw FileOperationRecoveryJournalError.invalidDeletionPath(entry.originalURL, entry.stagedURL)
            }
            return Entry(
                photoID: entry.photoID,
                sourcePath: entry.originalURL.standardizedFileURL.path,
                destinationPath: entry.stagedURL.standardizedFileURL.path
            )
        }
        return try FileOperationRecoveryJournal(
            record: Record(
                version: 1, operationID: UUID(), operation: .permanentDeletion, createdAt: Date(),
                entries: encodedEntries
            ), storage: storage)
    }

    nonisolated func complete() throws {
        guard FileManager.default.fileExists(atPath: journalURL.path) else { return }
        try FileManager.default.removeItem(at: journalURL)
    }

    /// Called only on a restore staging copy, before installing the library.
    /// Return paired installed paths so a missing original can be validated
    /// against its journaled rename/deletion counterpart without guessing.
    nonisolated static func relocateForRestore(
        directory: URL,
        relocate: (URL, String) throws -> URL
    ) throws -> [(photoID: UUID, source: URL, destination: URL)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return [] }
        var pairs: [(photoID: UUID, source: URL, destination: URL)] = []
        for url in try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        where url.pathExtension == "json" {
            let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: url))
            guard record.version == 1, !record.entries.isEmpty else {
                throw LibraryBackupService.ServiceError.invalidPackage
            }
            let entries = try record.entries.map { entry in
                let source = try relocate(URL(fileURLWithPath: entry.sourcePath), "Photos")
                let destination = try relocate(
                    URL(fileURLWithPath: entry.destinationPath),
                    record.operation == .rename ? "Photos" : "PendingDeletion"
                )
                pairs.append((entry.photoID, source, destination))
                return Entry(photoID: entry.photoID, sourcePath: source.path, destinationPath: destination.path)
            }
            try write(
                Record(
                    version: record.version, operationID: record.operationID,
                    operation: record.operation, createdAt: record.createdAt, entries: entries
                ), to: url)
        }
        return pairs
    }

    @MainActor
    static func recoverIncompleteOperations(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext
    ) -> RecoveryResult {
        let directory = journalDirectory(for: storage)
        let urls: [URL]
        switch journalURLs(in: directory) {
        case .success(let listed):
            urls = listed
        case .failure(let error):
            // A missing directory is normal (nothing pending). A directory
            // we cannot list is not: report it instead of silently
            // pretending the recovery pass was complete.
            Logger.swiftData.fault(
                "File operation recovery journal directory is unreadable; start-up may miss operations awaiting recovery: \(error.localizedDescription, privacy: .private)"
            )
            return RecoveryResult(
                recoveredOperations: 0,
                retainedOperations: 0,
                journalDirectoryUnreadable: true
            )
        }

        var recovered = 0
        var retained = 0
        let pending = parsePendingJournals(urls, retained: &retained)

        // One predicate fetch for every journal entry instead of a full-table
        // fetch per entry during startup recovery.
        let ids = Set(pending.flatMap { $0.record.entries.map(\.photoID) })
        let photosByID: [UUID: Photo]
        do {
            photosByID = try photos(ids: ids, in: modelContext)
        } catch {
            Logger.swiftData.error(
                "Recovery journal batch query failed: \(error.localizedDescription, privacy: .private)")
            return RecoveryResult(
                recoveredOperations: 0,
                retainedOperations: retained + pending.count
            )
        }

        for (url, record) in pending {
            let resolved =
                switch record.operation {
                case .rename: recoverRename(record.entries, storage: storage, photosByID: photosByID)
                case .permanentDeletion:
                    recoverPermanentDeletion(record.entries, storage: storage, photosByID: photosByID)
                }
            guard resolved else {
                retained += 1
                continue
            }
            do {
                try FileManager.default.removeItem(at: url)
                recovered += 1
            } catch {
                retained += 1
            }
        }
        return RecoveryResult(recoveredOperations: recovered, retainedOperations: retained)
    }

    private static func journalURLs(in directory: URL) -> Result<[URL], Error> {
        guard FileManager.default.fileExists(atPath: directory.path) else { return .success([]) }
        do {
            return .success(
                try FileManager.default.contentsOfDirectory(
                    at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
                ))
        } catch {
            return .failure(error)
        }
    }

    private static func parsePendingJournals(
        _ urls: [URL], retained: inout Int
    ) -> [(url: URL, record: Record)] {
        var pending: [(url: URL, record: Record)] = []
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                let record = try? JSONDecoder().decode(Record.self, from: data),
                record.version == 1, !record.entries.isEmpty
            else {
                retained += 1
                Logger.swiftData.error(
                    "Retained unparseable file operation recovery journal: \(url.lastPathComponent, privacy: .private)")
                continue
            }
            pending.append((url, record))
        }
        return pending
    }

    @MainActor
    private static func recoverRename(_ entries: [Entry], storage: PhotoStorage, photosByID: [UUID: Photo]) -> Bool {
        for entry in entries {
            let source = URL(fileURLWithPath: entry.sourcePath).standardizedFileURL
            let destination = URL(fileURLWithPath: entry.destinationPath).standardizedFileURL
            guard storage.isManagedPhotoDestination(source),
                storage.isManagedPhotoDestination(destination)
            else { return false }
            guard let photo = photosByID[entry.photoID] else { return false }
            let sourceExists = FileManager.default.fileExists(atPath: source.path)
            let destinationExists = FileManager.default.fileExists(atPath: destination.path)
            guard !sourceExists || storage.isManagedPhotoFile(source),
                !destinationExists || storage.isManagedPhotoFile(destination)
            else {
                return false
            }
            let storedURL = photo.fileURL.standardizedFileURL

            if storedURL == destination, destinationExists { continue }
            if storedURL == source, sourceExists, !destinationExists { continue }
            guard storedURL == source, destinationExists, !sourceExists else { return false }
            do {
                try storage.renameManagedPhoto(from: destination, to: source)
            } catch {
                Logger.swiftData.error("Rename recovery failed: \(error.localizedDescription, privacy: .private)")
                return false
            }
        }
        return true
    }

    @MainActor
    private static func recoverPermanentDeletion(_ entries: [Entry], storage: PhotoStorage, photosByID: [UUID: Photo])
        -> Bool
    {
        for entry in entries {
            if !recoverDeletion(entry, storage: storage, photosByID: photosByID) { return false }
        }
        return true
    }

    @MainActor
    private static func recoverDeletion(_ entry: Entry, storage: PhotoStorage, photosByID: [UUID: Photo]) -> Bool {
        let original = URL(fileURLWithPath: entry.sourcePath).standardizedFileURL
        let staged = URL(fileURLWithPath: entry.destinationPath).standardizedFileURL
        guard storage.isManagedPhotoDestination(original),
            storage.isDeletionStagingDestination(staged)
        else { return false }
        let originalExists = FileManager.default.fileExists(atPath: original.path)
        let stagedExists = FileManager.default.fileExists(atPath: staged.path)
        guard !originalExists || storage.isManagedPhotoFile(original),
            !stagedExists || storage.isDeletionStagingFile(staged)
        else {
            return false
        }
        if photosByID[entry.photoID] != nil {
            if originalExists, !stagedExists { return true }
            guard stagedExists, !originalExists else { return false }
            return restoreStagedDeletion(from: staged, to: original, storage: storage)
        }
        // A committed database deletion only permits deletion inside the
        // app-owned staging directory. An unexpected original is retained.
        guard !originalExists else { return false }
        guard stagedExists else { return true }
        return commitStagedDeletion(at: staged, storage: storage)
    }

    @MainActor
    private static func restoreStagedDeletion(from staged: URL, to original: URL, storage: PhotoStorage) -> Bool {
        do {
            try storage.restoreStagedDeletion(from: staged, to: original)
            return true
        } catch {
            Logger.swiftData.error(
                "Permanent deletion recovery failed: \(error.localizedDescription, privacy: .private)")
            return false
        }
    }

    @MainActor
    private static func commitStagedDeletion(at staged: URL, storage: PhotoStorage) -> Bool {
        do {
            try storage.commitStagedDeletion(at: staged)
            return true
        } catch {
            Logger.swiftData.error(
                "Permanent deletion cleanup recovery failed: \(error.localizedDescription, privacy: .private)")
            return false
        }
    }

    @MainActor
    private static func photos(ids: Set<UUID>, in modelContext: ModelContext) throws -> [UUID: Photo] {
        guard !ids.isEmpty else { return [:] }
        let fetched = try modelContext.fetch(
            FetchDescriptor<Photo>(
                predicate: #Predicate { ids.contains($0.id) }
            ))
        return Dictionary(fetched.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    nonisolated private static func journalDirectory(for storage: PhotoStorage) -> URL {
        storage.photosDirectory.deletingLastPathComponent().appendingPathComponent(directoryName, isDirectory: true)
    }

    nonisolated private static func write(_ record: Record, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(record).write(to: url, options: .atomic)
    }
}

enum FileOperationRecoveryJournalError: LocalizedError {
    case invalidRenamePath(URL, URL)
    case invalidDeletionPath(URL, URL)

    var errorDescription: String? {
        switch self {
        case .invalidRenamePath(let source, let destination):
            return "重命名恢复日志拒绝跨目录路径: \(source.path) -> \(destination.path)"
        case .invalidDeletionPath(let original, let staged):
            return "删除恢复日志拒绝非暂存路径: \(original.path) -> \(staged.path)"
        }
    }
}
