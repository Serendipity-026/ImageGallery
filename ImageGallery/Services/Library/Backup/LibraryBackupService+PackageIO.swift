//
//  LibraryBackupService+PackageIO.swift
//  ImageGallery
//
//  Package limits, manifest validation, file walking, checksums, SQLite
//  snapshots and capacity checks used by backup create/verify/restore.
//

import CryptoKit
import Foundation
import SQLite3
import os

nonisolated extension LibraryBackupService {
    struct PackageLimits: Sendable {
        static let v1 = Self(
            maximumManifestBytes: 16 * 1024 * 1024,
            maximumFileCount: 250_000,
            maximumTotalBytes: 8 * 1024 * 1024 * 1024 * 1024,
            maximumFileBytes: 16 * 1024 * 1024 * 1024,
            maximumPathDepth: 16,
            maximumPathLength: 1_024
        )

        let maximumManifestBytes: Int64
        let maximumFileCount: Int
        let maximumTotalBytes: Int64
        let maximumFileBytes: Int64
        let maximumPathDepth: Int
        let maximumPathLength: Int
    }

    static func verifyFiles(
        in payload: URL, manifest: Manifest,
        isCancelled: @Sendable () -> Bool,
        progress: @Sendable (Progress) -> Void
    ) throws {
        let limits = try packageLimits(for: manifest.formatVersion)
        let actual = try regularFiles(in: payload, maximumFileCount: limits.maximumFileCount)
        let listed = Set(manifest.files.map(\.path))
        for url in actual {
            let path = try relativePath(of: url, under: payload)
            guard listed.contains(path) else { throw ServiceError.unexpectedFile(path) }
        }
        var completedBytes: Int64 = 0
        for (index, entry) in manifest.files.enumerated() {
            guard !isCancelled() else { throw ServiceError.cancelled }
            completedBytes = try verifiedBytes(
                for: entry, in: payload, limits: limits, completedBytes: completedBytes
            )
            progress(
                .init(
                    phase: .verifying, completedFiles: index + 1, totalFiles: manifest.files.count,
                    completedBytes: completedBytes, totalBytes: manifest.totalByteCount))
        }
        guard completedBytes == manifest.totalByteCount else { throw ServiceError.invalidPackage }
    }

    /// Verifies one manifest entry against the payload and returns the running
    /// byte total after adding its size.
    private static func verifiedBytes(
        for entry: Manifest.File, in payload: URL, limits: PackageLimits, completedBytes: Int64
    ) throws -> Int64 {
        try validateRelativePath(entry.path, limits: limits)
        let url = payload.appendingPathComponent(entry.path).standardizedFileURL
        guard url.path.hasPrefix(payload.standardizedFileURL.path + "/") else {
            throw ServiceError.invalidPath(entry.path)
        }
        guard FileManager.default.fileExists(atPath: url.path) else { throw ServiceError.missingFile(entry.path) }
        guard try fileSize(at: url) == entry.byteCount else { throw ServiceError.sizeMismatch(entry.path) }
        guard try sha256(of: url) == entry.sha256 else { throw ServiceError.checksumMismatch(entry.path) }
        let (nextBytes, overflow) = completedBytes.addingReportingOverflow(entry.byteCount)
        guard !overflow, nextBytes <= limits.maximumTotalBytes else {
            throw ServiceError.resourceLimitExceeded
        }
        return nextBytes
    }

    static func validateDatabase(at url: URL) throws {
        var database: OpaquePointer?
        defer { if let database { sqlite3_close(database) } }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
            let database
        else { throw ServiceError.invalidPackage }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, "PRAGMA quick_check", -1, &statement, nil) == SQLITE_OK,
            sqlite3_step(statement) == SQLITE_ROW,
            let result = sqlite3_column_text(statement, 0),
            String(cString: result) == "ok"
        else { throw ServiceError.invalidPackage }
        sqlite3_finalize(statement)
        statement = nil
        guard sqlite3_prepare_v2(database, "SELECT Z_PLIST FROM Z_METADATA LIMIT 1", -1, &statement, nil) == SQLITE_OK,
            sqlite3_step(statement) == SQLITE_ROW,
            let bytes = sqlite3_column_blob(statement, 0)
        else { throw ServiceError.invalidPackage }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        guard let metadata = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let hashes = metadata["NSStoreModelVersionHashes"] as? [String: Any],
            Set(["Photo", "Folder", "Tag"]).isSubset(of: Set(hashes.keys))
        else {
            throw ServiceError.invalidPackage
        }
    }

    static func regularFiles(in root: URL, maximumFileCount: Int? = nil) throws -> [URL] {
        let directory = try root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard directory.isDirectory == true, directory.isSymbolicLink != true else {
            throw ServiceError.invalidPath(root.path)
        }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        // Without an error handler Foundation can silently skip unreadable subtrees.
        let failure = OSAllocatedUnfairLock<(any Error)?>(initialState: nil)
        guard
            let enumerator = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: Array(keys),
                errorHandler: { _, error in
                    failure.withLock { $0 = error }
                    return false
                }
            )
        else { throw CocoaError(.fileReadUnknown) }
        var files: [URL] = []
        for case let url as URL in enumerator {
            let values = try url.resourceValues(forKeys: keys)
            if values.isSymbolicLink == true { throw ServiceError.invalidPath(url.path) }
            if values.isRegularFile == true {
                files.append(url)
                if let maximumFileCount, files.count > maximumFileCount {
                    throw ServiceError.resourceLimitExceeded
                }
            }
        }
        if let error = failure.withLock({ $0 }) { throw error }
        return files.sorted { $0.path < $1.path }
    }

    static func isSQLiteStoreArtifact(_ url: URL, for databaseURL: URL?) -> Bool {
        guard let databaseURL else { return false }
        let path = url.standardizedFileURL.path
        let databasePath = databaseURL.standardizedFileURL.path
        return path == databasePath || path == databasePath + "-wal" || path == databasePath + "-shm"
    }

    static func sqliteSnapshotEstimate(for databaseURL: URL?) throws -> Int64 {
        guard let databaseURL else { return 0 }
        let databaseBytes = try fileSize(at: databaseURL)
        let walURL = URL(fileURLWithPath: databaseURL.path + "-wal")
        let walBytes = (try? fileSize(at: walURL)) ?? 0
        let (total, overflow) = databaseBytes.addingReportingOverflow(walBytes)
        guard !overflow, total >= 0 else { throw ServiceError.resourceLimitExceeded }
        return total
    }

    /// The SQLite backup API creates a transactionally consistent copy even if
    /// metadata changes are committed during the backup. Managed-original file
    /// mutations are held by `LibraryBackupActivity` while this runs.
    ///
    /// Blocking API: a busy source retries with `Thread.sleep`, so callers must
    /// stay off the main actor. `LibraryMaintenanceCoordinator.startBackup` runs
    /// `createBackup` inside a detached task for that reason.
    static func createSQLiteSnapshot(
        from sourceURL: URL,
        to destinationURL: URL,
        isCancelled: @Sendable () -> Bool
    ) throws {
        var source: OpaquePointer?
        var destination: OpaquePointer?
        defer {
            if let source { sqlite3_close(source) }
            if let destination { sqlite3_close(destination) }
        }
        guard sqlite3_open_v2(sourceURL.path, &source, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
            let source,
            sqlite3_open_v2(
                destinationURL.path, &destination, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX,
                nil) == SQLITE_OK,
            let destination
        else {
            throw ServiceError.databaseSnapshotFailed
        }
        sqlite3_busy_timeout(source, 2_000)
        sqlite3_busy_timeout(destination, 2_000)
        guard let backup = sqlite3_backup_init(destination, "main", source, "main") else {
            throw ServiceError.databaseSnapshotFailed
        }
        try copyDatabase(backup: backup, destination: destination, isCancelled: isCancelled)
    }

    /// Steps a SQLite online backup to completion and switches the snapshot to
    /// rollback-journal mode so the copy is self-contained.
    private static func copyDatabase(
        backup: OpaquePointer, destination: OpaquePointer, isCancelled: @Sendable () -> Bool
    ) throws {
        var finishedBackup = false
        defer {
            if !finishedBackup { sqlite3_backup_finish(backup) }
        }
        while true {
            guard !isCancelled() else { throw ServiceError.cancelled }
            switch sqlite3_backup_step(backup, 256) {
            case SQLITE_DONE:
                let finishResult = sqlite3_backup_finish(backup)
                finishedBackup = true
                guard finishResult == SQLITE_OK,
                    sqlite3_exec(destination, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK
                else {
                    throw ServiceError.databaseSnapshotFailed
                }
                return
            case SQLITE_OK:
                continue
            case SQLITE_BUSY, SQLITE_LOCKED:
                Thread.sleep(forTimeInterval: 0.05)
            default:
                sqlite3_backup_finish(backup)
                finishedBackup = true
                throw ServiceError.databaseSnapshotFailed
            }
        }
    }

    static func relativePath(of url: URL, under root: URL) throws -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else { throw ServiceError.invalidPath(path) }
        let relative = String(path.dropFirst(rootPath.count + 1))
        try validateRelativePath(relative, limits: try packageLimits(for: currentFormatVersion))
        return relative
    }

    static func validateRelativePath(_ path: String, limits: PackageLimits) throws {
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !path.isEmpty,
            path.utf8.count <= limits.maximumPathLength,
            components.count <= limits.maximumPathDepth,
            !path.hasPrefix("/"),
            !components.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." })
        else {
            throw ServiceError.invalidPath(path)
        }
    }

    static func packageLimits(for formatVersion: Int) throws -> PackageLimits {
        guard let limits = limitsByFormatVersion[formatVersion] else {
            throw ServiceError.unsupportedVersion(formatVersion)
        }
        return limits
    }

    static func validateManifest(_ manifest: Manifest, limits: PackageLimits) throws {
        guard manifest.files.count <= limits.maximumFileCount,
            manifest.totalByteCount >= 0,
            manifest.totalByteCount <= limits.maximumTotalBytes
        else {
            throw ServiceError.resourceLimitExceeded
        }
        var paths = Set<String>()
        var total: Int64 = 0
        for entry in manifest.files {
            try validateRelativePath(entry.path, limits: limits)
            guard entry.byteCount >= 0,
                entry.byteCount <= limits.maximumFileBytes,
                entry.sha256.count == 64,
                entry.sha256.allSatisfy({ $0.isHexDigit })
            else {
                throw ServiceError.resourceLimitExceeded
            }
            guard paths.insert(entry.path).inserted else { throw ServiceError.invalidPackage }
            let (nextTotal, overflow) = total.addingReportingOverflow(entry.byteCount)
            guard !overflow, nextTotal <= limits.maximumTotalBytes else {
                throw ServiceError.resourceLimitExceeded
            }
            total = nextTotal
        }
        guard total == manifest.totalByteCount else { throw ServiceError.invalidPackage }
    }

    static func fileSize(at url: URL) throws -> Int64 {
        Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
    }

    static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1024 * 1024), !data.isEmpty { hasher.update(data: data) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func requireSpace(
        at url: URL,
        bytes: Int64,
        availableCapacity: @Sendable (URL) throws -> Int64
    ) throws {
        let available = try availableCapacity(url)
        guard available >= bytes else { throw ServiceError.insufficientSpace(required: bytes, available: available) }
    }

    static func volumeAvailableCapacity(at url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
