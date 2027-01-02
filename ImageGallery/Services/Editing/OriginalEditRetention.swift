//
//  OriginalEditRetention.swift
//  ImageGallery
//
//  Durable ownership of the two managed files used by a copy-on-write edit.
//

import Foundation
import SwiftData
import os

/// Durable ownership of the two managed files used by a copy-on-write edit.
/// Live undo records pin versions across overlapping edit chains. After a
/// restart there are no undo records, so only persisted Photo references win.
@MainActor
enum OriginalEditRetention {
    private struct Record: Codable {
        let version: Int
        let id: UUID
        let filenames: [String]
        /// Older journals have no owner. Never guess which live history they
        /// belong to when invalidating one permanently deleted photo.
        let photoID: UUID?
    }

    struct RecoveryResult {
        let recovered: Int
        let retained: Int
    }

    @MainActor final class Lease {
        private let id: UUID
        private let storage: PhotoStorage
        private let container: ModelContainer
        private var released = false

        fileprivate init(id: UUID, storage: PhotoStorage, container: ModelContainer) {
            self.id = id
            self.storage = storage
            self.container = container
        }

        func discard() {
            guard !released else { return }
            released = true
            OriginalEditRetention.release(id: id, storage: storage, container: container)
        }

        deinit {
            guard !released else { return }
            let id = id
            let storage = storage
            let container = container
            Task { @MainActor in
                OriginalEditRetention.release(id: id, storage: storage, container: container)
            }
        }
    }

    private static var pins: [UUID: Set<String>] = [:]

    static func hold(
        original: URL, replacement: URL, storage: PhotoStorage, container: ModelContainer,
        photoID: UUID? = nil
    ) throws -> Lease {
        let id = UUID()
        let names = try [original, replacement].map { try relativePath(for: $0, storage: storage) }
        guard names[0] != names[1] else { throw CocoaError(.fileWriteInvalidFileName) }
        let record = Record(version: 1, id: id, filenames: names, photoID: photoID)
        let directory = directory(for: storage)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard try directory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        try JSONEncoder().encode(record).write(to: journalURL(id: id, storage: storage), options: .atomic)
        pins[id] = Set([original, replacement].map(PhotoFileReferenceIndex.path(for:)))
        return Lease(id: id, storage: storage, container: container)
    }

    /// Called only after database deletion commits. Live callbacks may still
    /// retain their leases, so deinit alone cannot release deleted histories.
    /// Errors retain journals for startup recovery; they never roll back an
    /// already committed database deletion.
    static func releaseAfterPurge(
        photoIDs: Set<UUID>, storage: PhotoStorage, container: ModelContainer
    ) -> [Error] {
        guard !photoIDs.isEmpty else { return [] }
        do {
            let ids = Array(photoIDs)
            let context = ModelContext(container)
            guard
                try context.fetchCount(
                    FetchDescriptor<Photo>(
                        predicate: #Predicate { ids.contains($0.id) }
                    )) == 0
            else { throw CocoaError(.fileWriteNoPermission) }
            let directory = directory(for: storage)
            guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
            guard try directory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let records = try pinnedRecords(in: directory, matching: photoIDs)
            // Release the whole deleted chain before examining references,
            // including overlapping A->B and B->C versions.
            for record in records { pins[record.id] = nil }
            return records.compactMap { cleanupFailure($0, storage: storage, container: container) }
        } catch { return [error] }
    }

    private static func pinnedRecords(in directory: URL, matching photoIDs: Set<UUID>) throws -> [Record] {
        let urls = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        var records: [Record] = []
        for url in urls where url.pathExtension == "json" {
            // Unknown or malformed ownership is not permission to unpin
            // another live operation. Normal startup recovery retains it.
            guard let record = try? JSONDecoder().decode(Record.self, from: Data(contentsOf: url)),
                record.version == 1, record.filenames.count == 2,
                Set(record.filenames).count == 2,
                url.lastPathComponent == "\(record.id.uuidString).json",
                let owner = record.photoID, photoIDs.contains(owner)
            else { continue }
            records.append(record)
        }
        return records
    }

    private static func cleanupFailure(
        _ record: Record, storage: PhotoStorage, container: ModelContainer
    ) -> Error? {
        do {
            try cleanup(record: record, storage: storage, container: container)
            return nil
        } catch {
            return error
        }
    }

    /// Safe at startup and also useful to retry compensation after maintenance
    /// temporarily prevented deletion. Active histories are never consumed.
    static func recover(storage: PhotoStorage, container: ModelContainer) -> RecoveryResult {
        let directory = directory(for: storage)
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return RecoveryResult(recovered: 0, retained: 0)
        }
        guard (try? directory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false else {
            return RecoveryResult(recovered: 0, retained: 1)
        }
        guard
            let urls = try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: nil
            )
        else { return RecoveryResult(recovered: 0, retained: 0) }
        var recovered = 0
        var retained = 0
        for url in urls where url.pathExtension == "json" {
            do {
                let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: url))
                guard record.version == 1, record.filenames.count == 2,
                    Set(record.filenames).count == 2,
                    url.lastPathComponent == "\(record.id.uuidString).json"
                else {
                    retained += 1
                    continue
                }
                guard pins[record.id] == nil else { continue }
                try cleanup(record: record, storage: storage, container: container)
                recovered += 1
            } catch {
                retained += 1
                Logger.app.error(
                    "Retained original-version recovery journal: \(error.localizedDescription, privacy: .private)")
            }
        }
        return RecoveryResult(recovered: recovered, retained: retained)
    }

    private static func release(id: UUID, storage: PhotoStorage, container: ModelContainer) {
        pins[id] = nil
        // Retry only this lease; never sweep an unrelated live operation.
        do {
            guard try directory(for: storage).resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
            else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let url = journalURL(id: id, storage: storage)
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: url))
            guard record.version == 1, record.id == id, record.filenames.count == 2,
                Set(record.filenames).count == 2
            else { return }
            try cleanup(record: record, storage: storage, container: container)
        } catch {
            Logger.app.error("Deferred original-version reclamation: \(error.localizedDescription, privacy: .private)")
        }
    }

    private static func cleanup(record: Record, storage: PhotoStorage, container: ModelContainer) throws {
        guard try directory(for: storage).resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let urls = try record.filenames.map { name -> URL in
            let components = name.split(separator: "/", omittingEmptySubsequences: false)
            guard !name.hasPrefix("/"), !components.isEmpty,
                components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
            else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let url = storage.photosDirectory.appendingPathComponent(name)
            guard storage.isManagedPhotoDestination(url) else { throw CocoaError(.fileReadCorruptFile) }
            return url
        }
        let context = ModelContext(container)
        let protected = try PhotoFileReferenceIndex.paths(in: context)
            .union(pins.values.reduce(into: Set<String>()) { $0.formUnion($1) })
        for url in urls {
            guard !protected.contains(PhotoFileReferenceIndex.path(for: url)),
                FileManager.default.fileExists(atPath: url.path)
            else { continue }
            try storage.delete(photoURL: url)
        }
        try FileManager.default.removeItem(at: journalURL(id: record.id, storage: storage))
    }

    private static func relativePath(for url: URL, storage: PhotoStorage) throws -> String {
        guard storage.isManagedPhotoDestination(url) else { throw CocoaError(.fileWriteInvalidFileName) }
        let root = storage.photosDirectory.standardizedFileURL.path + "/"
        let path = url.deletingLastPathComponent().standardizedFileURL
            .appendingPathComponent(url.lastPathComponent).path
        guard path.hasPrefix(root) else { throw CocoaError(.fileWriteInvalidFileName) }
        return String(path.dropFirst(root.count))
    }

    private static func directory(for storage: PhotoStorage) -> URL {
        storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("OriginalEdits", isDirectory: true)
    }

    private static func journalURL(id: UUID, storage: PhotoStorage) -> URL {
        directory(for: storage).appendingPathComponent("\(id.uuidString).json")
    }
}
