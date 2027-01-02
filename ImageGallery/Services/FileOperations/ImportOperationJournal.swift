//
//  ImportOperationJournal.swift
//  ImageGallery
//
//  Durable journal for files copied during an import operation. It closes the
//  crash window between FileManager.copyItem and SwiftData persistence.
//

import Foundation
import SwiftData
import os

/// Serializes a single import's on-disk recovery journal.
///
/// A destination is recorded *before* copying. On the next launch, recovery
/// removes only recorded managed files that have no corresponding `Photo`
/// record. This deliberately favors retaining a file over deleting one when a
/// database query or filesystem operation cannot be verified.
actor ImportOperationJournal {
    struct RecoveryResult: Sendable, Equatable {
        let recoveredOperations: Int
        let deletedOrphanFiles: Int
        let retainedOperations: Int
        /// The journal directory exists but could not be listed, so an
        /// unresolved import may be hidden from this run's recovery.
        let journalDirectoryUnreadable: Bool

        init(
            recoveredOperations: Int,
            deletedOrphanFiles: Int,
            retainedOperations: Int,
            journalDirectoryUnreadable: Bool = false
        ) {
            self.recoveredOperations = recoveredOperations
            self.deletedOrphanFiles = deletedOrphanFiles
            self.retainedOperations = retainedOperations
            self.journalDirectoryUnreadable = journalDirectoryUnreadable
        }
    }

    private struct Record: Codable {
        let version: Int
        let operationID: UUID
        let createdAt: Date
        var plannedFilenames: [String]
    }

    private static let directoryName = "ImportOperations"
    private let storage: PhotoStorage
    private let journalURL: URL
    private var record: Record

    init(storage: PhotoStorage) throws {
        self.storage = storage
        let directory = Self.journalDirectory(for: storage)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let operationID = UUID()
        journalURL = directory.appendingPathComponent("\(operationID.uuidString).json")
        record = Record(
            version: 1,
            operationID: operationID,
            createdAt: Date(),
            plannedFilenames: []
        )
        try Self.write(record, to: journalURL)
    }

    /// Persists a managed destination before its copy starts.
    func recordPlannedDestination(_ destination: URL) throws {
        guard let filename = Self.managedFilename(for: destination, storage: storage) else {
            throw ImportOperationJournalError.unmanagedDestination(destination)
        }
        guard !record.plannedFilenames.contains(filename) else { return }
        record.plannedFilenames.append(filename)
        try Self.write(record, to: journalURL)
    }

    /// Removes the journal after all planned files are either persisted or
    /// compensated. A failed removal is left for conservative startup recovery.
    func complete() throws {
        guard FileManager.default.fileExists(atPath: journalURL.path) else { return }
        try FileManager.default.removeItem(at: journalURL)
    }

    private struct RecoveryCounts {
        var recoveredOperations = 0
        var deletedOrphanFiles = 0
        var retainedOperations = 0
    }

    /// Cleans incomplete imports after the persistent container is available.
    /// Existing database records always win over a stale journal entry.
    @MainActor
    static func recoverIncompleteOperations(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext
    ) -> RecoveryResult {
        guard let journalURLs = journalFileURLs(in: journalDirectory(for: storage)) else {
            return RecoveryResult(
                recoveredOperations: 0,
                deletedOrphanFiles: 0,
                retainedOperations: 0,
                journalDirectoryUnreadable: true
            )
        }

        let candidates = journalURLs.filter { $0.pathExtension == "json" }
        guard !candidates.isEmpty else {
            return RecoveryResult(recoveredOperations: 0, deletedOrphanFiles: 0, retainedOperations: 0)
        }
        let references: Set<String>
        do {
            references = try PhotoFileReferenceIndex.paths(in: modelContext)
        } catch {
            Logger.importer.error(
                "Cannot verify original file references; retaining import recovery files: \(error.localizedDescription, privacy: .private)"
            )
            return RecoveryResult(recoveredOperations: 0, deletedOrphanFiles: 0, retainedOperations: candidates.count)
        }

        var counts = RecoveryCounts()
        for journalURL in candidates {
            recoverJournal(at: journalURL, storage: storage, references: references, counts: &counts)
        }

        return RecoveryResult(
            recoveredOperations: counts.recoveredOperations,
            deletedOrphanFiles: counts.deletedOrphanFiles,
            retainedOperations: counts.retainedOperations
        )
    }

    /// Returns nil only when an existing journal directory cannot be listed.
    /// A missing directory is normal and yields an empty list.
    private static func journalFileURLs(in directory: URL) -> [URL]? {
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        do {
            return try FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
        } catch {
            // A missing directory is normal (nothing pending). A directory
            // we cannot list is not: report it instead of silently
            // pretending the recovery pass was complete.
            Logger.importer.fault(
                "Import recovery journal directory is unreadable; start-up may miss incomplete imports: \(error.localizedDescription, privacy: .private)"
            )
            return nil
        }
    }

    private static func recoverJournal(
        at journalURL: URL,
        storage: PhotoStorage,
        references: Set<String>,
        counts: inout RecoveryCounts
    ) {
        guard let data = try? Data(contentsOf: journalURL),
            let record = try? JSONDecoder().decode(Record.self, from: data),
            record.version == 1
        else {
            counts.retainedOperations += 1
            Logger.importer.error(
                "Retained unparseable import recovery journal: \(journalURL.lastPathComponent, privacy: .private)")
            return
        }

        var canRemoveJournal = true
        for filename in record.plannedFilenames {
            if !recoverPlannedFile(filename, storage: storage, references: references, counts: &counts) {
                canRemoveJournal = false
            }
        }
        finishJournal(at: journalURL, canRemove: canRemoveJournal, counts: &counts)
    }

    /// Returns false when the journal must be retained for a later retry.
    private static func recoverPlannedFile(
        _ filename: String,
        storage: PhotoStorage,
        references: Set<String>,
        counts: inout RecoveryCounts
    ) -> Bool {
        guard let fileURL = managedURL(for: filename, storage: storage) else { return false }
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return true }

        do {
            if references.contains(PhotoFileReferenceIndex.path(for: fileURL)) { return true }
            try storage.delete(photoURL: fileURL)
            counts.deletedOrphanFiles += 1
            return true
        } catch {
            // Keep the journal for a later retry. Never delete blindly
            // when SwiftData cannot prove the file is orphaned.
            Logger.importer.error(
                "Import recovery incomplete: \(filename, privacy: .private) - \(error.localizedDescription, privacy: .private)"
            )
            return false
        }
    }

    private static func finishJournal(
        at journalURL: URL,
        canRemove: Bool,
        counts: inout RecoveryCounts
    ) {
        guard canRemove else {
            counts.retainedOperations += 1
            return
        }
        do {
            try FileManager.default.removeItem(at: journalURL)
            counts.recoveredOperations += 1
        } catch {
            counts.retainedOperations += 1
        }
    }

    private static func journalDirectory(for storage: PhotoStorage) -> URL {
        storage.photosDirectory
            .deletingLastPathComponent()
            .appendingPathComponent(directoryName, isDirectory: true)
    }

    private static func managedFilename(for destination: URL, storage: PhotoStorage) -> String? {
        let filename = destination.lastPathComponent
        guard !filename.isEmpty,
            filename != ".",
            filename != "..",
            destination.deletingLastPathComponent().standardizedFileURL == storage.photosDirectory.standardizedFileURL
        else {
            return nil
        }
        return filename
    }

    private static func managedURL(for filename: String, storage: PhotoStorage) -> URL? {
        guard !filename.isEmpty,
            filename == URL(fileURLWithPath: filename).lastPathComponent,
            filename != ".",
            filename != ".."
        else {
            return nil
        }
        return storage.photosDirectory.appendingPathComponent(filename)
    }

    private static func write(_ record: Record, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(record).write(to: url, options: .atomic)
    }
}

enum ImportOperationJournalError: LocalizedError {
    case unmanagedDestination(URL)

    var errorDescription: String? {
        switch self {
        case .unmanagedDestination(let url):
            return "导入恢复日志拒绝非图库文件路径: \(url.path)"
        }
    }
}
