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

    /// Cleans incomplete imports after the persistent container is available.
    /// Existing database records always win over a stale journal entry.
    @MainActor
    static func recoverIncompleteOperations(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext
    ) -> RecoveryResult {
        let directory = journalDirectory(for: storage)
        guard let journalURLs = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return RecoveryResult(recoveredOperations: 0, deletedOrphanFiles: 0, retainedOperations: 0)
        }

        var recoveredOperations = 0
        var deletedOrphanFiles = 0
        var retainedOperations = 0

        for journalURL in journalURLs where journalURL.pathExtension == "json" {
            guard let data = try? Data(contentsOf: journalURL),
                  let record = try? JSONDecoder().decode(Record.self, from: data),
                  record.version == 1 else {
                retainedOperations += 1
                Logger.importer.error("保留无法解析的导入恢复日志: \(journalURL.lastPathComponent, privacy: .private)")
                continue
            }

            var canRemoveJournal = true
            for filename in record.plannedFilenames {
                guard let fileURL = managedURL(for: filename, storage: storage) else {
                    canRemoveJournal = false
                    continue
                }
                guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }

                let descriptor = FetchDescriptor<Photo>(
                    predicate: #Predicate<Photo> { $0.fileURL == fileURL }
                )
                do {
                    if try modelContext.fetchCount(descriptor) > 0 {
                        continue
                    }
                    try storage.delete(photoURL: fileURL)
                    deletedOrphanFiles += 1
                } catch {
                    // Keep the journal for a later retry. Never delete blindly
                    // when SwiftData cannot prove the file is orphaned.
                    canRemoveJournal = false
                    Logger.importer.error("导入恢复未完成: \(filename, privacy: .private) - \(error.localizedDescription, privacy: .private)")
                }
            }

            if canRemoveJournal {
                do {
                    try FileManager.default.removeItem(at: journalURL)
                    recoveredOperations += 1
                } catch {
                    retainedOperations += 1
                }
            } else {
                retainedOperations += 1
            }
        }

        return RecoveryResult(
            recoveredOperations: recoveredOperations,
            deletedOrphanFiles: deletedOrphanFiles,
            retainedOperations: retainedOperations
        )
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
              destination.deletingLastPathComponent().standardizedFileURL == storage.photosDirectory.standardizedFileURL else {
            return nil
        }
        return filename
    }

    private static func managedURL(for filename: String, storage: PhotoStorage) -> URL? {
        guard !filename.isEmpty,
              filename == URL(fileURLWithPath: filename).lastPathComponent,
              filename != ".",
              filename != ".." else {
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
        case let .unmanagedDestination(url):
            return "导入恢复日志拒绝非图库文件路径: \(url.path)"
        }
    }
}
