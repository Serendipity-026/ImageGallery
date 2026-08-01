import CryptoKit
import Foundation

/// Creates and restores self-describing, versioned library packages.
/// Restore is deliberately performed before SwiftData opens the store.
nonisolated enum LibraryBackupService {
    static let packageExtension = "imagegallerybackup"
    static let currentFormatVersion = 1
    static let currentSchemaVersion = ImageGalleryLibraryFormat.currentSchemaVersion
    private static let manifestName = "manifest.json"
    private static let payloadName = "Library"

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
        case sizeMismatch(String)
        case checksumMismatch(String)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .invalidPackage: return "The selected file is not a valid ImageGallery backup."
            case let .unsupportedVersion(version): return "Backup format version \(version) is not supported."
            case let .unsupportedSchemaVersion(version): return "Library schema version \(version) is not supported."
            case let .insufficientSpace(required, available): return "Not enough free space (required \(required) bytes, available \(available) bytes)."
            case let .missingFile(path): return "The backup is missing \(path)."
            case let .unexpectedFile(path): return "The backup contains an unlisted file: \(path)."
            case let .invalidPath(path): return "The backup contains an unsafe path: \(path)."
            case let .sizeMismatch(path): return "The size of \(path) does not match the manifest."
            case let .checksumMismatch(path): return "The checksum of \(path) does not match the manifest."
            case .cancelled: return "The operation was cancelled."
            }
        }
    }

    static func createBackup(
        libraryRoot: URL,
        destination: URL,
        schemaVersion: String = currentSchemaVersion,
        preferencesData: Data? = nil,
        availableCapacity: @Sendable (URL) throws -> Int64 = volumeAvailableCapacity,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (Progress) -> Void = { _ in }
    ) throws -> Report {
        let fm = FileManager.default
        let sourceFiles = try regularFiles(in: libraryRoot)
        let sourceBytes = try sourceFiles.reduce(Int64.zero) { partial, url in
            partial + (try fileSize(at: url))
        }
        let totalBytes = sourceBytes + Int64(preferencesData?.count ?? 0)
        let totalFileCount = sourceFiles.count + (preferencesData == nil ? 0 : 1)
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
        for (index, source) in sourceFiles.enumerated() {
            guard !isCancelled() else { throw ServiceError.cancelled }
            let relative = try relativePath(of: source, under: libraryRoot)
            let target = staging.appendingPathComponent(payloadName, isDirectory: true).appendingPathComponent(relative)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: target)
            let size = try fileSize(at: target)
            entries.append(.init(path: relative, byteCount: size, sha256: try sha256(of: target)))
            completedBytes += size
            progress(.init(phase: .copying, completedFiles: index + 1, totalFiles: totalFileCount, completedBytes: completedBytes, totalBytes: totalBytes))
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
            progress(.init(phase: .copying, completedFiles: totalFileCount, totalFiles: totalFileCount, completedBytes: completedBytes, totalBytes: totalBytes))
        }

        let manifest = Manifest(formatVersion: currentFormatVersion, schemaVersion: schemaVersion, createdAt: .now, files: entries.sorted { $0.path < $1.path }, totalByteCount: totalBytes)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: staging.appendingPathComponent(manifestName), options: .atomic)
        _ = try verifyPackage(at: staging, isCancelled: isCancelled, progress: progress)
        guard !fm.fileExists(atPath: destination.path) else { throw CocoaError(.fileWriteFileExists) }
        try fm.moveItem(at: staging, to: destination)
        progress(.init(phase: .complete, completedFiles: entries.count, totalFiles: entries.count, completedBytes: totalBytes, totalBytes: totalBytes))
        return Report(fileCount: entries.count, totalByteCount: totalBytes, packageURL: destination)
    }

    static func verifyPackage(
        at packageURL: URL,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (Progress) -> Void = { _ in }
    ) throws -> Manifest {
        let manifestURL = packageURL.appendingPathComponent(manifestName)
        guard let data = try? Data(contentsOf: manifestURL) else { throw ServiceError.invalidPackage }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        guard let manifest = try? decoder.decode(Manifest.self, from: data) else { throw ServiceError.invalidPackage }
        guard manifest.formatVersion == currentFormatVersion else { throw ServiceError.unsupportedVersion(manifest.formatVersion) }
        guard ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains(
            manifest.schemaVersion
        ) else {
            throw ServiceError.unsupportedSchemaVersion(manifest.schemaVersion)
        }
        let payload = packageURL.appendingPathComponent(payloadName, isDirectory: true)
        let actual = try regularFiles(in: payload)
        let listed = Set(manifest.files.map(\.path))
        for url in actual {
            let path = try relativePath(of: url, under: payload)
            guard listed.contains(path) else { throw ServiceError.unexpectedFile(path) }
        }
        var completedBytes: Int64 = 0
        for (index, entry) in manifest.files.enumerated() {
            guard !isCancelled() else { throw ServiceError.cancelled }
            try validateRelativePath(entry.path)
            let url = payload.appendingPathComponent(entry.path).standardizedFileURL
            guard url.path.hasPrefix(payload.standardizedFileURL.path + "/") else { throw ServiceError.invalidPath(entry.path) }
            guard FileManager.default.fileExists(atPath: url.path) else { throw ServiceError.missingFile(entry.path) }
            guard try fileSize(at: url) == entry.byteCount else { throw ServiceError.sizeMismatch(entry.path) }
            guard try sha256(of: url) == entry.sha256 else { throw ServiceError.checksumMismatch(entry.path) }
            completedBytes += entry.byteCount
            progress(.init(phase: .verifying, completedFiles: index + 1, totalFiles: manifest.files.count, completedBytes: completedBytes, totalBytes: manifest.totalByteCount))
        }
        guard completedBytes == manifest.totalByteCount else { throw ServiceError.invalidPackage }
        return manifest
    }

    /// Atomically replaces the library root. The current root is retained until
    /// the verified replacement is installed; any failure restores it.
    static func restoreBackup(
        at packageURL: URL,
        libraryRoot: URL,
        availableCapacity: @Sendable (URL) throws -> Int64 = volumeAvailableCapacity,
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
        let replacement = libraryRoot.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).restore-staging", isDirectory: true)
        let previous = libraryRoot.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).restore-previous", isDirectory: true)
        defer { try? fm.removeItem(at: replacement); try? fm.removeItem(at: previous) }
        try fm.copyItem(at: packageURL.appendingPathComponent(payloadName, isDirectory: true), to: replacement)
        guard !isCancelled() else { throw ServiceError.cancelled }
        progress(.init(phase: .restoring, completedFiles: manifest.files.count, totalFiles: manifest.files.count, completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
        var movedCurrent = false
        do {
            if fm.fileExists(atPath: libraryRoot.path) {
                try fm.moveItem(at: libraryRoot, to: previous)
                movedCurrent = true
            }
            try beforeReplacementInstall()
            try fm.moveItem(at: replacement, to: libraryRoot)
        } catch {
            if movedCurrent, !fm.fileExists(atPath: libraryRoot.path) { try? fm.moveItem(at: previous, to: libraryRoot) }
            throw error
        }
        try? fm.removeItem(at: previous)
        progress(.init(phase: .complete, completedFiles: manifest.files.count, totalFiles: manifest.files.count, completedBytes: manifest.totalByteCount, totalBytes: manifest.totalByteCount))
        return Report(fileCount: manifest.files.count, totalByteCount: manifest.totalByteCount, packageURL: packageURL)
    }

    private static func regularFiles(in root: URL) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys)) else { return [] }
        var files: [URL] = []
        for case let url as URL in enumerator {
            let values = try url.resourceValues(forKeys: keys)
            if values.isSymbolicLink == true { throw ServiceError.invalidPath(url.path) }
            if values.isRegularFile == true { files.append(url) }
        }
        return files.sorted { $0.path < $1.path }
    }

    private static func relativePath(of url: URL, under root: URL) throws -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else { throw ServiceError.invalidPath(path) }
        let relative = String(path.dropFirst(rootPath.count + 1))
        try validateRelativePath(relative)
        return relative
    }

    private static func validateRelativePath(_ path: String) throws {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.split(separator: "/", omittingEmptySubsequences: false).contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
            throw ServiceError.invalidPath(path)
        }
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
