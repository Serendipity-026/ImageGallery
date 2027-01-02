//
//  LibraryRestoreTransaction.swift
//  ImageGallery
//
//  Durable directory-swap journal for crash-safe library restore.
//

import Foundation

/// A durable directory-swap journal outside the live library. Until the real
/// ModelContainer has opened, startup rolls an interrupted swap back to the
/// previous library. Paths are derived from a UUID rather than trusted JSON.
nonisolated enum LibraryRestoreTransaction {
    private enum Phase: String, Codable { case prepared, installed, committed }

    private struct Record: Codable {
        let version: Int
        let id: UUID
        let hadPrevious: Bool
        var phase: Phase
    }

    enum RecoveryError: LocalizedError {
        case unresolved(URL)

        var errorDescription: String? {
            switch self {
            case .unresolved(let url):
                "An unfinished library restore needs recovery. The preserved data and journal are at \(url.path)."
            }
        }
    }

    static func journalURL(for root: URL) -> URL {
        root.deletingLastPathComponent().appendingPathComponent(
            ".\(root.lastPathComponent).ImageGalleryRestoreTransaction.json"
        )
    }

    static func previousURL(for root: URL, id: UUID) -> URL {
        root.deletingLastPathComponent().appendingPathComponent(
            ".\(id.uuidString).restore-previous", isDirectory: true
        )
    }

    static func begin(root: URL, id: UUID) throws {
        let fm = FileManager.default
        let journal = journalURL(for: root)
        guard !fm.fileExists(atPath: journal.path) else {
            throw RecoveryError.unresolved(journal)
        }
        try write(
            Record(version: 1, id: id, hadPrevious: fm.fileExists(atPath: root.path), phase: .prepared), root: root)
    }

    /// Worker mode may open only the UUID staging directory belonging to a
    /// prepared transaction, never an arbitrary supplied library path.
    static func permitsValidation(staging: URL, root: URL) throws -> Bool {
        guard let record = try read(root: root), record.phase == .prepared else { return false }
        let expected = root.deletingLastPathComponent().appendingPathComponent(
            ".\(record.id.uuidString).restore-staging", isDirectory: true
        )
        let values = try staging.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return staging.standardizedFileURL.path == expected.standardizedFileURL.path && values.isDirectory == true
            && values.isSymbolicLink != true
    }

    static func markInstalled(root: URL) throws {
        guard var record = try read(root: root) else {
            throw RecoveryError.unresolved(journalURL(for: root))
        }
        record.phase = .installed
        try write(record, root: root)
    }

    /// Called only after opening the installed store with the actual app schema.
    /// Persist commitment before cleanup so another crash never rolls back a
    /// library that has already been accepted for normal use.
    static func commit(root: URL, onCommitted: () throws -> Void = {}) throws {
        guard var record = try read(root: root) else { return }
        guard record.phase == .installed || record.phase == .committed,
            FileManager.default.fileExists(atPath: root.path)
        else {
            throw RecoveryError.unresolved(journalURL(for: root))
        }
        record.phase = .committed
        try write(record, root: root)
        try onCommitted()
        try cleanupCommitted(record, root: root)
    }

    /// Idempotent across interruptions during rollback itself. Unconfirmed new
    /// data is quarantined, never recursively deleted to make room for old data.
    static func recover(root: URL, onCommitted: () throws -> Void = {}) throws {
        guard let record = try read(root: root) else { return }
        let fm = FileManager.default
        if record.phase == .committed {
            guard fm.fileExists(atPath: root.path) else {
                throw RecoveryError.unresolved(journalURL(for: root))
            }
            try onCommitted()
            try cleanupCommitted(record, root: root)
            return
        }
        let previous = previousURL(for: root, id: record.id)
        if fm.fileExists(atPath: previous.path) {
            if fm.fileExists(atPath: root.path) {
                let preserved = root.deletingLastPathComponent().appendingPathComponent(
                    ".\(UUID().uuidString).restore-unconfirmed", isDirectory: true
                )
                try fm.moveItem(at: root, to: preserved)
            }
            try fm.moveItem(at: previous, to: root)
        } else {
            // A prepared record may have been written before the first rename,
            // or rollback may already have restored the old root before exit.
            guard fm.fileExists(atPath: root.path) || !record.hadPrevious else {
                throw RecoveryError.unresolved(journalURL(for: root))
            }
            if !record.hadPrevious, record.phase == .installed {
                // No previous library existed. Keep the prevalidated installed
                // data; the normal open still has to succeed before commit.
                return
            }
        }
        let staging = root.deletingLastPathComponent().appendingPathComponent(
            ".\(record.id.uuidString).restore-staging", isDirectory: true
        )
        if fm.fileExists(atPath: staging.path) { try fm.removeItem(at: staging) }
        try fm.removeItem(at: journalURL(for: root))
    }

    private static func cleanupCommitted(_ record: Record, root: URL) throws {
        let fm = FileManager.default
        let previous = previousURL(for: root, id: record.id)
        if fm.fileExists(atPath: previous.path) { try fm.removeItem(at: previous) }
        try fm.removeItem(at: journalURL(for: root))
    }

    private static func read(root: URL) throws -> Record? {
        let url = journalURL(for: root)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        guard let record = try? JSONDecoder().decode(Record.self, from: data), record.version == 1 else {
            throw RecoveryError.unresolved(url)
        }
        return record
    }

    private static func write(_ record: Record, root: URL) throws {
        try JSONEncoder().encode(record).write(to: journalURL(for: root), options: .atomic)
    }
}
