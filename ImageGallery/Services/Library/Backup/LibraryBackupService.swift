//
//  LibraryBackupService.swift
//  ImageGallery
//
//  Creates, verifies, and restores self-describing, versioned library packages.
//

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
    static let manifestName = "manifest.json"
    static let payloadName = "Library"

    /// Resource limits are part of the on-disk backup format contract. Keep
    /// them versioned with the reader so a future format can intentionally
    /// evolve without silently relaxing validation for older packages.
    static let limitsByFormatVersion: [Int: PackageLimits] = [
        currentFormatVersion: .v1
    ]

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
            case .unsupportedVersion(let version): return "Backup format version \(version) is not supported."
            case .unsupportedSchemaVersion(let version): return "Library schema version \(version) is not supported."
            case .insufficientSpace(let required, let available):
                return "Not enough free space (required \(required) bytes, available \(available) bytes)."
            case .missingFile(let path): return "The backup is missing \(path)."
            case .unexpectedFile(let path): return "The backup contains an unlisted file: \(path)."
            case .invalidPath(let path): return "The backup contains an unsafe path: \(path)."
            case .resourceLimitExceeded: return "The backup exceeds supported safety limits."
            case .sizeMismatch(let path): return "The size of \(path) does not match the manifest."
            case .checksumMismatch(let path): return "The checksum of \(path) does not match the manifest."
            case .cancelled: return "The operation was cancelled."
            case .databaseSnapshotFailed: return "The library database could not be captured safely."
            case .restoreRecoveryPreserved(let path):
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
            totalBytes <= limits.maximumTotalBytes
        else {
            throw ServiceError.resourceLimitExceeded
        }
        try requireSpace(
            at: destination.deletingLastPathComponent(),
            bytes: totalBytes,
            availableCapacity: availableCapacity
        )
        progress(
            .init(
                phase: .preflight, completedFiles: 0, totalFiles: totalFileCount, completedBytes: 0,
                totalBytes: totalBytes))

        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString).backup-staging", isDirectory: true)
        defer { try? fm.removeItem(at: staging) }
        try fm.createDirectory(
            at: staging.appendingPathComponent(payloadName, isDirectory: true), withIntermediateDirectories: true)

        var stagingState = StagingState(
            payload: staging.appendingPathComponent(payloadName, isDirectory: true),
            totalFileCount: totalFileCount, totalBytes: totalBytes
        )
        if let databaseURL {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = try relativePath(of: databaseURL, under: libraryRoot)
            let target = stagingState.payload.appendingPathComponent(relative)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try createSQLiteSnapshot(from: databaseURL, to: target, isCancelled: isCancelled)
            // The backup API can create transient WAL shared-memory sidecars
            // while normalizing the destination. The standalone snapshot is
            // already checkpointed, so those runtime artifacts must not enter
            // the manifest.
            try? fm.removeItem(at: URL(fileURLWithPath: target.path + "-wal"))
            try? fm.removeItem(at: URL(fileURLWithPath: target.path + "-shm"))
            try recordStagedFile(target, relativePath: relative, state: &stagingState, progress: progress)
        }
        for source in sourceFiles {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = try relativePath(of: source, under: libraryRoot)
            let target = stagingState.payload.appendingPathComponent(relative)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: target)
            try recordStagedFile(target, relativePath: relative, state: &stagingState, progress: progress)
        }

        if let preferencesData {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = LibraryBackupPreferences.fileName
            let target = stagingState.payload.appendingPathComponent(relative)
            try preferencesData.write(to: target, options: .atomic)
            try recordStagedFile(target, relativePath: relative, state: &stagingState, progress: progress)
        }

        let entries = stagingState.entries
        let actualTotalBytes = entries.reduce(Int64.zero) { $0 + $1.byteCount }
        let manifest = Manifest(
            formatVersion: currentFormatVersion, schemaVersion: schemaVersion, createdAt: .now,
            files: entries.sorted { $0.path < $1.path }, totalByteCount: actualTotalBytes)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: staging.appendingPathComponent(manifestName), options: .atomic)
        _ = try verifyPackage(at: staging, isCancelled: isCancelled, progress: progress)
        guard !fm.fileExists(atPath: destination.path) else { throw CocoaError(.fileWriteFileExists) }
        try fm.moveItem(at: staging, to: destination)
        progress(
            .init(
                phase: .complete, completedFiles: entries.count, totalFiles: entries.count,
                completedBytes: actualTotalBytes, totalBytes: actualTotalBytes))
        return Report(fileCount: entries.count, totalByteCount: actualTotalBytes, packageURL: destination)
    }

    private struct StagingState {
        let payload: URL
        let totalFileCount: Int
        let totalBytes: Int64
        var entries: [Manifest.File] = []
        var completedBytes: Int64 = 0
        var completedFiles = 0
    }

    /// Adds one staged payload file to the manifest and reports copy progress.
    private static func recordStagedFile(
        _ target: URL, relativePath: String, state: inout StagingState,
        progress: @Sendable (Progress) -> Void
    ) throws {
        let size = try fileSize(at: target)
        state.entries.append(.init(path: relativePath, byteCount: size, sha256: try sha256(of: target)))
        state.completedBytes += size
        state.completedFiles += 1
        progress(
            .init(
                phase: .copying, completedFiles: state.completedFiles, totalFiles: state.totalFileCount,
                completedBytes: state.completedBytes, totalBytes: state.totalBytes))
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
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let manifest = try? decoder.decode(Manifest.self, from: data) else { throw ServiceError.invalidPackage }
        let limits = try packageLimits(for: manifest.formatVersion)
        guard
            ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains(
                manifest.schemaVersion
            )
        else {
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
        let replacement = libraryRoot.deletingLastPathComponent().appendingPathComponent(
            ".\(transactionID.uuidString).restore-staging", isDirectory: true)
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
            progress(
                .init(
                    phase: .restoring, completedFiles: manifest.files.count, totalFiles: manifest.files.count,
                    completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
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
        progress(
            .init(
                phase: .complete, completedFiles: manifest.files.count, totalFiles: manifest.files.count,
                completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
        return Report(fileCount: manifest.files.count, totalByteCount: manifest.totalByteCount, packageURL: packageURL)
    }

}
