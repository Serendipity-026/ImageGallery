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

@MainActor
final class FileOperationRecoveryJournal {
    struct RecoveryResult: Sendable, Equatable {
        let recoveredOperations: Int
        let retainedOperations: Int
    }

    struct RenameEntry {
        let photoID: UUID
        let sourceURL: URL
        let destinationURL: URL
    }

    struct PermanentDeletionEntry {
        let photoID: UUID
        let originalURL: URL
        let stagedURL: URL
    }

    private enum Operation: String, Codable {
        case rename
        case permanentDeletion
    }

    private struct Entry: Codable {
        let photoID: UUID
        let sourcePath: String
        let destinationPath: String
    }

    private struct Record: Codable {
        let version: Int
        let operationID: UUID
        let operation: Operation
        let createdAt: Date
        let entries: [Entry]
    }

    private static let directoryName = "FileOperations"
    private let journalURL: URL

    private init(record: Record, storage: PhotoStorage) throws {
        let directory = Self.journalDirectory(for: storage)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        journalURL = directory.appendingPathComponent("\(record.operationID.uuidString).json")
        try Self.write(record, to: journalURL)
    }

    static func rename(storage: PhotoStorage = .shared, entries: [RenameEntry]) throws -> FileOperationRecoveryJournal {
        let encodedEntries = try entries.map { entry -> Entry in
            guard isDirectSiblingMove(from: entry.sourceURL, to: entry.destinationURL) else {
                throw FileOperationRecoveryJournalError.invalidRenamePath(entry.sourceURL, entry.destinationURL)
            }
            return Entry(
                photoID: entry.photoID,
                sourcePath: entry.sourceURL.standardizedFileURL.path,
                destinationPath: entry.destinationURL.standardizedFileURL.path
            )
        }
        return try FileOperationRecoveryJournal(record: Record(
            version: 1, operationID: UUID(), operation: .rename, createdAt: Date(), entries: encodedEntries
        ), storage: storage)
    }

    static func permanentDeletion(
        storage: PhotoStorage = .shared,
        entries: [PermanentDeletionEntry]
    ) throws -> FileOperationRecoveryJournal {
        let encodedEntries = try entries.map { entry -> Entry in
            guard isStagingPath(entry.stagedURL, storage: storage),
                  !entry.originalURL.lastPathComponent.isEmpty else {
                throw FileOperationRecoveryJournalError.invalidDeletionPath(entry.originalURL, entry.stagedURL)
            }
            return Entry(
                photoID: entry.photoID,
                sourcePath: entry.originalURL.standardizedFileURL.path,
                destinationPath: entry.stagedURL.standardizedFileURL.path
            )
        }
        return try FileOperationRecoveryJournal(record: Record(
            version: 1, operationID: UUID(), operation: .permanentDeletion, createdAt: Date(), entries: encodedEntries
        ), storage: storage)
    }

    func complete() throws {
        guard FileManager.default.fileExists(atPath: journalURL.path) else { return }
        try FileManager.default.removeItem(at: journalURL)
    }

    static func recoverIncompleteOperations(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext
    ) -> RecoveryResult {
        let directory = journalDirectory(for: storage)
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else {
            return RecoveryResult(recoveredOperations: 0, retainedOperations: 0)
        }

        var recovered = 0
        var retained = 0
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let record = try? JSONDecoder().decode(Record.self, from: data),
                  record.version == 1, !record.entries.isEmpty else {
                retained += 1
                Logger.swiftData.error("保留无法解析的文件操作恢复日志: \(url.lastPathComponent, privacy: .public)")
                continue
            }

            let resolved = switch record.operation {
            case .rename: recoverRename(record.entries, storage: storage, modelContext: modelContext)
            case .permanentDeletion: recoverPermanentDeletion(record.entries, storage: storage, modelContext: modelContext)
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

    private static func recoverRename(_ entries: [Entry], storage: PhotoStorage, modelContext: ModelContext) -> Bool {
        for entry in entries {
            let source = URL(fileURLWithPath: entry.sourcePath).standardizedFileURL
            let destination = URL(fileURLWithPath: entry.destinationPath).standardizedFileURL
            guard isDirectSiblingMove(from: source, to: destination) else { return false }
            let storedPhoto: Photo?
            do {
                storedPhoto = try photo(id: entry.photoID, in: modelContext)
            } catch {
                return false
            }
            guard let photo = storedPhoto else { return false }
            let sourceExists = FileManager.default.fileExists(atPath: source.path)
            let destinationExists = FileManager.default.fileExists(atPath: destination.path)
            let storedURL = photo.fileURL.standardizedFileURL

            if storedURL == destination, destinationExists { continue }
            if storedURL == source, sourceExists, !destinationExists { continue }
            guard storedURL == source, destinationExists, !sourceExists else { return false }
            do {
                try FileManager.default.moveItem(at: destination, to: source)
            } catch {
                Logger.swiftData.error("重命名恢复失败: \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
        return true
    }

    private static func recoverPermanentDeletion(_ entries: [Entry], storage: PhotoStorage, modelContext: ModelContext) -> Bool {
        for entry in entries {
            let original = URL(fileURLWithPath: entry.sourcePath).standardizedFileURL
            let staged = URL(fileURLWithPath: entry.destinationPath).standardizedFileURL
            guard isStagingPath(staged, storage: storage) else { return false }
            let originalExists = FileManager.default.fileExists(atPath: original.path)
            let stagedExists = FileManager.default.fileExists(atPath: staged.path)

            let storedPhoto: Photo?
            do {
                storedPhoto = try photo(id: entry.photoID, in: modelContext)
            } catch {
                return false
            }
            if storedPhoto != nil {
                if originalExists, !stagedExists { continue }
                guard stagedExists, !originalExists else { return false }
                do {
                    try storage.restoreStagedDeletion(from: staged, to: original)
                } catch {
                    Logger.swiftData.error("永久删除恢复失败: \(error.localizedDescription, privacy: .public)")
                    return false
                }
            } else {
                // A committed database deletion only permits deletion inside the
                // app-owned staging directory. An unexpected original is retained.
                guard !originalExists else { return false }
                if stagedExists {
                    do { try storage.commitStagedDeletion(at: staged) }
                    catch {
                        Logger.swiftData.error("永久删除清理恢复失败: \(error.localizedDescription, privacy: .public)")
                        return false
                    }
                }
            }
        }
        return true
    }

    private static func photo(id: UUID, in modelContext: ModelContext) throws -> Photo? {
        try modelContext.fetch(FetchDescriptor<Photo>()).first { $0.id == id }
    }

    private static func journalDirectory(for storage: PhotoStorage) -> URL {
        storage.photosDirectory.deletingLastPathComponent().appendingPathComponent(directoryName, isDirectory: true)
    }

    private static func isDirectSiblingMove(from source: URL, to destination: URL) -> Bool {
        let source = source.standardizedFileURL
        let destination = destination.standardizedFileURL
        return !source.lastPathComponent.isEmpty
            && !destination.lastPathComponent.isEmpty
            && source.lastPathComponent != "." && source.lastPathComponent != ".."
            && destination.lastPathComponent != "." && destination.lastPathComponent != ".."
            && source.deletingLastPathComponent() == destination.deletingLastPathComponent()
    }

    private static func isStagingPath(_ url: URL, storage: PhotoStorage) -> Bool {
        let normalized = url.standardizedFileURL
        return !normalized.lastPathComponent.isEmpty
            && normalized.deletingLastPathComponent() == storage.deletionStagingDirectory.standardizedFileURL
    }

    private static func write(_ record: Record, to url: URL) throws {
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
        case let .invalidRenamePath(source, destination):
            return "重命名恢复日志拒绝跨目录路径: \(source.path) -> \(destination.path)"
        case let .invalidDeletionPath(original, staged):
            return "删除恢复日志拒绝非暂存路径: \(original.path) -> \(staged.path)"
        }
    }
}
