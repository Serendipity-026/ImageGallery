import CryptoKit
import Foundation
import SQLite3
import os

/// Creates and restores self-describing, versioned library packages.
/// Restore is deliberately performed before SwiftData opens the store.
nonisolated enum LibraryBackupService {
    static let packageExtension = "imagegallerybackup"
    static let currentFormatVersion = 1
    static let currentSchemaVersion = ImageGalleryLibraryFormat.currentSchemaVersion
    private static let manifestName = "manifest.json"
    private static let payloadName = "Library"

    /// Resource limits are part of the on-disk backup format contract. Keep
    /// them versioned with the reader so a future format can intentionally
    /// evolve without silently relaxing validation for older packages.
    private static let limitsByFormatVersion: [Int: PackageLimits] = [
        currentFormatVersion: .v1
    ]

    private struct PackageLimits: Sendable {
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

    struct Manifest: Codable, Equatable, Sendable {
        struct File: Codable, Equatable, Sendable {
            let path: String
            let byteCount: Int64
            let sha256: String
        }

        let formatVersion: Int
        let schemaVersion: String
        let createdAt: Date
        let files: [File]
        let totalByteCount: Int64
    }

    struct Progress: Sendable, Equatable {
        enum Phase: String, Sendable { case preflight, copying, verifying, restoring, complete }
        let phase: Phase
        let completedFiles: Int
        let totalFiles: Int
        let completedBytes: Int64
        let totalBytes: Int64
    }

    struct Report: Sendable, Equatable {
        let fileCount: Int
        let totalByteCount: Int64
        let packageURL: URL
    }

    enum ServiceError: LocalizedError, Equatable {
        case invalidPackage
        case unsupportedVersion(Int)
        case unsupportedSchemaVersion(String)
        case insufficientSpace(required: Int64, available: Int64)
        case missingFile(String)
        case unexpectedFile(String)
        case invalidPath(String)
        case resourceLimitExceeded
        case sizeMismatch(String)
        case checksumMismatch(String)
        case cancelled
        case databaseSnapshotFailed
        case restoreRecoveryPreserved(String)

        var errorDescription: String? {
            switch self {
            case .invalidPackage: return "The selected file is not a valid ImageGallery backup."
            case let .unsupportedVersion(version): return "Backup format version \(version) is not supported."
            case let .unsupportedSchemaVersion(version): return "Library schema version \(version) is not supported."
            case let .insufficientSpace(required, available): return "Not enough free space (required \(required) bytes, available \(available) bytes)."
            case let .missingFile(path): return "The backup is missing \(path)."
            case let .unexpectedFile(path): return "The backup contains an unlisted file: \(path)."
            case let .invalidPath(path): return "The backup contains an unsafe path: \(path)."
            case .resourceLimitExceeded: return "The backup exceeds supported safety limits."
            case let .sizeMismatch(path): return "The size of \(path) does not match the manifest."
            case let .checksumMismatch(path): return "The checksum of \(path) does not match the manifest."
            case .cancelled: return "The operation was cancelled."
            case .databaseSnapshotFailed: return "The library database could not be captured safely."
            case let .restoreRecoveryPreserved(path):
                return "The restore could not complete. Your previous library was preserved at \(path)."
            }
        }
    }

    static func createBackup(
        libraryRoot: URL,
        destination: URL,
        schemaVersion: String = currentSchemaVersion,
        databaseURL: URL? = nil,
        preferencesData: Data? = nil,
        availableCapacity: @Sendable (URL) throws -> Int64 = volumeAvailableCapacity,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (Progress) -> Void = { _ in }
    ) throws -> Report {
        let fm = FileManager.default
        let limits = try packageLimits(for: currentFormatVersion)
        let sourceFiles = try regularFiles(in: libraryRoot, maximumFileCount: limits.maximumFileCount)
            .filter { !isSQLiteStoreArtifact($0, for: databaseURL) }
        let sourceBytes = try sourceFiles.reduce(Int64.zero) { partial, url in
            let size = try fileSize(at: url)
            guard size <= limits.maximumFileBytes else { throw ServiceError.resourceLimitExceeded }
            let (total, overflow) = partial.addingReportingOverflow(size)
            guard !overflow, total <= limits.maximumTotalBytes else {
                throw ServiceError.resourceLimitExceeded
            }
            return total
        }
        // A WAL-backed store can contain newly allocated pages that have not
        // been checkpointed into the main file yet. The SQLite snapshot may
        // therefore be larger than the main store alone; reserve both sizes
        // so the backup does not start with an optimistic space estimate.
        let databaseEstimate = try sqliteSnapshotEstimate(for: databaseURL)
        let preferencesBytes = Int64(preferencesData?.count ?? 0)
        guard preferencesBytes <= limits.maximumFileBytes else {
            throw ServiceError.resourceLimitExceeded
        }
        let (sourceAndDatabaseBytes, databaseOverflow) = sourceBytes.addingReportingOverflow(databaseEstimate)
        let (totalBytes, totalOverflow) = sourceAndDatabaseBytes.addingReportingOverflow(preferencesBytes)
        let totalFileCount = sourceFiles.count + (preferencesData == nil ? 0 : 1) + (databaseURL == nil ? 0 : 1)
        guard !databaseOverflow,
              !totalOverflow,
              totalFileCount <= limits.maximumFileCount,
              totalBytes >= 0,
              totalBytes <= limits.maximumTotalBytes else {
            throw ServiceError.resourceLimitExceeded
        }
        try requireSpace(
            at: destination.deletingLastPathComponent(),
            bytes: totalBytes,
            availableCapacity: availableCapacity
        )
        progress(.init(phase: .preflight, completedFiles: 0, totalFiles: totalFileCount, completedBytes: 0, totalBytes: totalBytes))

        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString).backup-staging", isDirectory: true)
        defer { try? fm.removeItem(at: staging) }
        try fm.createDirectory(at: staging.appendingPathComponent(payloadName, isDirectory: true), withIntermediateDirectories: true)

        var entries: [Manifest.File] = []
        var completedBytes: Int64 = 0
        var completedFiles = 0
        if let databaseURL {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = try relativePath(of: databaseURL, under: libraryRoot)
            let target = staging.appendingPathComponent(payloadName, isDirectory: true).appendingPathComponent(relative)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try createSQLiteSnapshot(from: databaseURL, to: target, isCancelled: isCancelled)
            // The backup API can create transient WAL shared-memory sidecars
            // while normalizing the destination. The standalone snapshot is
            // already checkpointed, so those runtime artifacts must not enter
            // the manifest.
            try? fm.removeItem(at: URL(fileURLWithPath: target.path + "-wal"))
            try? fm.removeItem(at: URL(fileURLWithPath: target.path + "-shm"))
            let size = try fileSize(at: target)
            entries.append(.init(path: relative, byteCount: size, sha256: try sha256(of: target)))
            completedBytes += size
            completedFiles = 1
            progress(.init(phase: .copying, completedFiles: completedFiles, totalFiles: totalFileCount, completedBytes: completedBytes, totalBytes: totalBytes))
        }
        for source in sourceFiles {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = try relativePath(of: source, under: libraryRoot)
            let target = staging.appendingPathComponent(payloadName, isDirectory: true).appendingPathComponent(relative)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: target)
            let size = try fileSize(at: target)
            entries.append(.init(path: relative, byteCount: size, sha256: try sha256(of: target)))
            completedBytes += size
            completedFiles += 1
            progress(.init(phase: .copying, completedFiles: completedFiles, totalFiles: totalFileCount, completedBytes: completedBytes, totalBytes: totalBytes))
        }

        if let preferencesData {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = LibraryBackupPreferences.fileName
            let target = staging.appendingPathComponent(payloadName, isDirectory: true)
                .appendingPathComponent(relative)
            try preferencesData.write(to: target, options: .atomic)
            let size = try fileSize(at: target)
            entries.append(.init(path: relative, byteCount: size, sha256: try sha256(of: target)))
            completedBytes += size
            completedFiles += 1
            progress(.init(phase: .copying, completedFiles: completedFiles, totalFiles: totalFileCount, completedBytes: completedBytes, totalBytes: totalBytes))
        }

        let actualTotalBytes = entries.reduce(Int64.zero) { $0 + $1.byteCount }
        let manifest = Manifest(formatVersion: currentFormatVersion, schemaVersion: schemaVersion, createdAt: .now, files: entries.sorted { $0.path < $1.path }, totalByteCount: actualTotalBytes)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: staging.appendingPathComponent(manifestName), options: .atomic)
        _ = try verifyPackage(at: staging, isCancelled: isCancelled, progress: progress)
        guard !fm.fileExists(atPath: destination.path) else { throw CocoaError(.fileWriteFileExists) }
        try fm.moveItem(at: staging, to: destination)
        progress(.init(phase: .complete, completedFiles: entries.count, totalFiles: entries.count, completedBytes: actualTotalBytes, totalBytes: actualTotalBytes))
        return Report(fileCount: entries.count, totalByteCount: actualTotalBytes, packageURL: destination)
    }

    static func verifyPackage(
        at packageURL: URL,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (Progress) -> Void = { _ in }
    ) throws -> Manifest {
        let manifestURL = packageURL.appendingPathComponent(manifestName)
        let formatLimits = try packageLimits(for: currentFormatVersion)
        guard let manifestByteCount = try? fileSize(at: manifestURL) else {
            throw ServiceError.invalidPackage
        }
        guard manifestByteCount <= formatLimits.maximumManifestBytes else {
            throw ServiceError.resourceLimitExceeded
        }
        guard let data = try? Data(contentsOf: manifestURL) else { throw ServiceError.invalidPackage }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        guard let manifest = try? decoder.decode(Manifest.self, from: data) else { throw ServiceError.invalidPackage }
        let limits = try packageLimits(for: manifest.formatVersion)
        guard ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains(
            manifest.schemaVersion
        ) else {
            throw ServiceError.unsupportedSchemaVersion(manifest.schemaVersion)
        }
        try validateManifest(manifest, limits: limits)
        let payload = packageURL.appendingPathComponent(payloadName, isDirectory: true)
        try verifyFiles(in: payload, manifest: manifest, isCancelled: isCancelled, progress: progress)
        // A hash-valid directory is not necessarily a library. An empty
        // library still has a real store; reject missing/ambiguous stores and
        // non-CoreData SQLite files before offering a destructive restore.
        let stores = manifest.files.filter {
            $0.path == "default.store" || $0.path == "ImageGallery.store"
        }
        guard stores.count == 1, let store = stores.first else { throw ServiceError.invalidPackage }
        try validateDatabase(at: payload.appendingPathComponent(store.path))
        return manifest
    }

    private static func verifyFiles(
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
            try validateRelativePath(entry.path, limits: limits)
            let url = payload.appendingPathComponent(entry.path).standardizedFileURL
            guard url.path.hasPrefix(payload.standardizedFileURL.path + "/") else { throw ServiceError.invalidPath(entry.path) }
            guard FileManager.default.fileExists(atPath: url.path) else { throw ServiceError.missingFile(entry.path) }
            guard try fileSize(at: url) == entry.byteCount else { throw ServiceError.sizeMismatch(entry.path) }
            guard try sha256(of: url) == entry.sha256 else { throw ServiceError.checksumMismatch(entry.path) }
            let (nextBytes, overflow) = completedBytes.addingReportingOverflow(entry.byteCount)
            guard !overflow, nextBytes <= limits.maximumTotalBytes else {
                throw ServiceError.resourceLimitExceeded
            }
            completedBytes = nextBytes
            progress(.init(phase: .verifying, completedFiles: index + 1, totalFiles: manifest.files.count, completedBytes: completedBytes, totalBytes: manifest.totalByteCount))
        }
        guard completedBytes == manifest.totalByteCount else { throw ServiceError.invalidPackage }
    }

    /// Atomically replaces the library root. The current root is retained until
    /// the verified replacement is installed; any failure restores it.
    static func restoreBackup(
        at packageURL: URL,
        libraryRoot: URL,
        availableCapacity: @Sendable (URL) throws -> Int64 = volumeAvailableCapacity,
        validateReplacement: (URL) throws -> Void,
        beforeReplacementInstall: @Sendable () throws -> Void = {},
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (Progress) -> Void = { _ in }
    ) throws -> Report {
        let manifest = try verifyPackage(at: packageURL, isCancelled: isCancelled, progress: progress)
        let fm = FileManager.default
        try requireSpace(
            at: libraryRoot.deletingLastPathComponent(),
            bytes: manifest.totalByteCount,
            availableCapacity: availableCapacity
        )
        let transactionID = UUID()
        let replacement = libraryRoot.deletingLastPathComponent().appendingPathComponent(".\(transactionID.uuidString).restore-staging", isDirectory: true)
        let previous = LibraryRestoreTransaction.previousURL(for: libraryRoot, id: transactionID)
        // The replacement contains only copied backup data and is always safe
        // to discard. The previous library is different: it is the user's
        // last known-good copy until the replacement has been installed.
        defer { try? fm.removeItem(at: replacement) }
        try LibraryRestoreTransaction.begin(root: libraryRoot, id: transactionID)
        do {
            try fm.copyItem(at: packageURL.appendingPathComponent(payloadName, isDirectory: true), to: replacement)
            // The package can change on an external volume during the copy.
            // Check the actual staging tree before SwiftData mutates it.
            try verifyFiles(in: replacement, manifest: manifest, isCancelled: isCancelled, progress: { _ in })
            try validateReplacement(replacement)
            guard !isCancelled() else { throw ServiceError.cancelled }
            progress(.init(phase: .restoring, completedFiles: manifest.files.count, totalFiles: manifest.files.count, completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
            if fm.fileExists(atPath: libraryRoot.path) {
                try fm.moveItem(at: libraryRoot, to: previous)
            }
            try beforeReplacementInstall()
            try fm.moveItem(at: replacement, to: libraryRoot)
            try LibraryRestoreTransaction.markInstalled(root: libraryRoot)
        } catch {
            do {
                try LibraryRestoreTransaction.recover(root: libraryRoot)
            } catch {
                throw ServiceError.restoreRecoveryPreserved(previous.path)
            }
            throw error
        }
        // The previous root and journal remain until the normal app opens its
        // ModelContainer successfully and explicitly commits the transaction.
        progress(.init(phase: .complete, completedFiles: manifest.files.count, totalFiles: manifest.files.count, completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
        return Report(fileCount: manifest.files.count, totalByteCount: manifest.totalByteCount, packageURL: packageURL)
    }

    private static func validateDatabase(at url: URL) throws {
        var database: OpaquePointer?
        defer { if let database { sqlite3_close(database) } }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              let database else { throw ServiceError.invalidPackage }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, "PRAGMA quick_check", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW,
              let result = sqlite3_column_text(statement, 0),
              String(cString: result) == "ok" else { throw ServiceError.invalidPackage }
        sqlite3_finalize(statement)
        statement = nil
        guard sqlite3_prepare_v2(database, "SELECT Z_PLIST FROM Z_METADATA LIMIT 1", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW,
              let bytes = sqlite3_column_blob(statement, 0) else { throw ServiceError.invalidPackage }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        guard let metadata = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let hashes = metadata["NSStoreModelVersionHashes"] as? [String: Any],
              Set(["Photo", "Folder", "Tag"]).isSubset(of: Set(hashes.keys)) else {
            throw ServiceError.invalidPackage
        }
    }

    private static func regularFiles(in root: URL, maximumFileCount: Int? = nil) throws -> [URL] {
        let directory = try root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard directory.isDirectory == true, directory.isSymbolicLink != true else {
            throw ServiceError.invalidPath(root.path)
        }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        // Without an error handler Foundation can silently skip unreadable subtrees.
        let failure = OSAllocatedUnfairLock<(any Error)?>(initialState: nil)
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: Array(keys),
            errorHandler: { _, error in
                failure.withLock { $0 = error }
                return false
            }
        ) else { throw CocoaError(.fileReadUnknown) }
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

    private static func isSQLiteStoreArtifact(_ url: URL, for databaseURL: URL?) -> Bool {
        guard let databaseURL else { return false }
        let path = url.standardizedFileURL.path
        let databasePath = databaseURL.standardizedFileURL.path
        return path == databasePath || path == databasePath + "-wal" || path == databasePath + "-shm"
    }

    private static func sqliteSnapshotEstimate(for databaseURL: URL?) throws -> Int64 {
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
    private static func createSQLiteSnapshot(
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
              sqlite3_open_v2(destinationURL.path, &destination, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              let destination else {
            throw ServiceError.databaseSnapshotFailed
        }
        sqlite3_busy_timeout(source, 2_000)
        sqlite3_busy_timeout(destination, 2_000)
        guard let backup = sqlite3_backup_init(destination, "main", source, "main") else {
            throw ServiceError.databaseSnapshotFailed
        }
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
                      sqlite3_exec(destination, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK else {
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

    private static func relativePath(of url: URL, under root: URL) throws -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else { throw ServiceError.invalidPath(path) }
        let relative = String(path.dropFirst(rootPath.count + 1))
        try validateRelativePath(relative, limits: try packageLimits(for: currentFormatVersion))
        return relative
    }

    private static func validateRelativePath(_ path: String, limits: PackageLimits) throws {
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !path.isEmpty,
              path.utf8.count <= limits.maximumPathLength,
              components.count <= limits.maximumPathDepth,
              !path.hasPrefix("/"),
              !components.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
            throw ServiceError.invalidPath(path)
        }
    }

    private static func packageLimits(for formatVersion: Int) throws -> PackageLimits {
        guard let limits = limitsByFormatVersion[formatVersion] else {
            throw ServiceError.unsupportedVersion(formatVersion)
        }
        return limits
    }

    private static func validateManifest(_ manifest: Manifest, limits: PackageLimits) throws {
        guard manifest.files.count <= limits.maximumFileCount,
              manifest.totalByteCount >= 0,
              manifest.totalByteCount <= limits.maximumTotalBytes else {
            throw ServiceError.resourceLimitExceeded
        }
        var paths = Set<String>()
        var total: Int64 = 0
        for entry in manifest.files {
            try validateRelativePath(entry.path, limits: limits)
            guard entry.byteCount >= 0,
                  entry.byteCount <= limits.maximumFileBytes,
                  entry.sha256.count == 64,
                  entry.sha256.allSatisfy({ $0.isHexDigit }) else {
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

    private static func fileSize(at url: URL) throws -> Int64 {
        Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
    }

    private static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url); defer { try? handle.close() }
        var hasher = SHA256()
        while let data = try handle.read(upToCount: 1024 * 1024), !data.isEmpty { hasher.update(data: data) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func requireSpace(
        at url: URL,
        bytes: Int64,
        availableCapacity: @Sendable (URL) throws -> Int64
    ) throws {
        let available = try availableCapacity(url)
        guard available >= bytes else { throw ServiceError.insufficientSpace(required: bytes, available: available) }
    }

    private static func volumeAvailableCapacity(at url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
