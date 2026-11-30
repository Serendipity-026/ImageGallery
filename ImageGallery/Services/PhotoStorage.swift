//
//  PhotoStorage.swift
//  ImageGallery
//
//  App-managed photo storage.
//  Copies imported files into Application Support/ImageGallery/Photos and stages
//  permanent deletions until SwiftData changes are saved.
//

import Foundation
import os

/// App-owned photo storage. This stays nonisolated because FileManager work is
/// thread-safe and import code calls it from non-actor contexts.
nonisolated final class PhotoStorage: Sendable {
    static let shared = PhotoStorage(rootDirectory: AppRuntimeEnvironment.storageRoot())

    /// Application Support/ImageGallery/Photos/, created on first initialization.
    let photosDirectory: URL
    let deletionStagingDirectory: URL
    /// A non-throwing initializer remains compatible with existing startup and
    /// test call sites, while this value makes a first-launch disk or
    /// permission failure observable before a later file transaction fails.
    let initializationErrorDescription: String?

    nonisolated init(rootDirectory: URL? = nil) {
        // Application Support should exist on macOS, but fall back to Pictures for
        // unusual CI or filesystem states instead of crashing during startup.
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Pictures", isDirectory: true)
        let root = rootDirectory ?? appSupport
            .appendingPathComponent("ImageGallery", isDirectory: true)
        photosDirectory = root
            .appendingPathComponent("Photos", isDirectory: true)
        deletionStagingDirectory = root
            .appendingPathComponent("PendingDeletion", isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: photosDirectory, withIntermediateDirectories: true
            )
            try FileManager.default.createDirectory(
                at: deletionStagingDirectory, withIntermediateDirectories: true
            )
            initializationErrorDescription = nil
        } catch {
            initializationErrorDescription = error.localizedDescription
            Logger.app.error("图库存储初始化失败: \(error.localizedDescription, privacy: .private)")
        }
        // Imported files are the user's managed originals. They must remain
        // eligible for Time Machine backup; only regenerable caches may opt out.
        enableBackups(for: root, label: "存储根目录")
        enableBackups(for: photosDirectory, label: "Photos/ 目录")
    }

    private func enableBackups(for directory: URL, label: String) {
        var directory = directory
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = false
        do {
            try directory.setResourceValues(resourceValues)
        } catch {
            Logger.app.warning("无法启用 \(label, privacy: .private) 备份: \(error.localizedDescription, privacy: .private)")
        }
    }

    /// 把外部文件复制到应用 Photos 目录，返回新的 URL。
    /// - 命名规则：`{UUID}_{原文件名}` 避免冲突
    @discardableResult
    func importFile(from sourceURL: URL) throws -> URL {
        let destURL = try makeImportDestination(for: sourceURL)
        try copyImportFile(from: sourceURL, to: destURL)
        return destURL
    }

    /// Reserves a destination name without creating a file. Import recovery
    /// journals this path before the copy begins, so a process crash cannot
    /// leave an untracked managed file behind.
    func makeImportDestination(for sourceURL: URL) throws -> URL {
        try makeImportDestination(for: sourceURL, filenameExtension: nil)
    }

    /// As above, but the managed copy may carry a different extension than the
    /// source when its bytes disagree with the source name.
    func makeImportDestination(for sourceURL: URL, filenameExtension: String?) throws -> URL {
        try ensureInitialized()
        try FileManager.default.createDirectory(
            at: photosDirectory, withIntermediateDirectories: true
        )
        let name: String
        if let ext = filenameExtension?.lowercased(), !ext.isEmpty {
            name = sourceURL.deletingPathExtension().lastPathComponent + "." + ext
        } else {
            name = sourceURL.lastPathComponent
        }
        let uniqueName = "\(UUID().uuidString)_\(name)"
        return photosDirectory.appendingPathComponent(uniqueName)
    }

    /// Copies an import source to a previously journaled managed destination.
    func copyImportFile(from sourceURL: URL, to destURL: URL) throws {
        try ensureInitialized()
        guard isManagedPhotoDestination(destURL) else {
            throw PhotoStorageError.invalidManagedPhotoDestination(destURL)
        }
        try LibraryBackupActivity.performFileMutation {
            do {
                try FileManager.default.copyItem(at: sourceURL, to: destURL)
            } catch {
                throw PhotoStorageError.copyFailed(sourceURL, error)
            }
        }
    }

    /// 永久删除应用 Photos 目录里的文件。
    func delete(photoURL: URL) throws {
        try ensureInitialized()
        guard isManagedPhotoFile(photoURL) else {
            throw PhotoStorageError.invalidManagedPhotoFile(photoURL)
        }
        try LibraryBackupActivity.performFileMutation {
            do {
                try FileManager.default.removeItem(at: photoURL)
            } catch {
                throw PhotoStorageError.deleteFailed(photoURL, error)
            }
        }
    }

    /// Moves a managed file to an isolated staging directory. The returned URL
    /// can be restored if the database transaction fails.
    func stageForDeletion(photoURL: URL) throws -> URL {
        let stagedURL = try makeDeletionStagingDestination(for: photoURL)
        return try stageForDeletion(photoURL: photoURL, to: stagedURL)
    }

    /// Reserves a staging path before a destructive move. The caller can record
    /// it in a recovery journal before the filesystem changes.
    func makeDeletionStagingDestination(for photoURL: URL) throws -> URL {
        try ensureInitialized()
        guard isManagedPhotoFile(photoURL) else {
            throw PhotoStorageError.invalidManagedPhotoFile(photoURL)
        }
        try FileManager.default.createDirectory(
            at: deletionStagingDirectory,
            withIntermediateDirectories: true
        )
        return deletionStagingDirectory
            .appendingPathComponent("\(UUID().uuidString)_\(photoURL.lastPathComponent)")
    }

    /// Moves a file to an already-reserved staging path.
    func stageForDeletion(photoURL: URL, to stagedURL: URL) throws -> URL {
        try ensureInitialized()
        guard isManagedPhotoFile(photoURL) else {
            throw PhotoStorageError.invalidManagedPhotoFile(photoURL)
        }
        guard isDeletionStagingDestination(stagedURL) else {
            throw PhotoStorageError.invalidDeletionStagingDestination(stagedURL)
        }
        return try LibraryBackupActivity.performFileMutation {
            do {
                try FileManager.default.moveItem(at: photoURL, to: stagedURL)
                return stagedURL
            } catch {
                throw PhotoStorageError.deleteFailed(photoURL, error)
            }
        }
    }

    func restoreStagedDeletion(from stagedURL: URL, to originalURL: URL) throws {
        try ensureInitialized()
        guard isDeletionStagingFile(stagedURL) else {
            throw PhotoStorageError.invalidDeletionStagingFile(stagedURL)
        }
        guard isManagedPhotoDestination(originalURL) else {
            throw PhotoStorageError.invalidManagedPhotoDestination(originalURL)
        }
        try LibraryBackupActivity.performFileMutation {
            try FileManager.default.moveItem(at: stagedURL, to: originalURL)
        }
    }

    func commitStagedDeletion(at stagedURL: URL) throws {
        try ensureInitialized()
        guard isDeletionStagingFile(stagedURL) else {
            throw PhotoStorageError.invalidDeletionStagingFile(stagedURL)
        }
        try LibraryBackupActivity.performFileMutation {
            try FileManager.default.removeItem(at: stagedURL)
        }
    }

    func renameManagedPhoto(from sourceURL: URL, to destinationURL: URL) throws {
        try ensureInitialized()
        guard isManagedPhotoFile(sourceURL) else {
            throw PhotoStorageError.invalidManagedPhotoFile(sourceURL)
        }
        guard isManagedPhotoDestination(destinationURL) else {
            throw PhotoStorageError.invalidManagedPhotoDestination(destinationURL)
        }
        try LibraryBackupActivity.performFileMutation {
            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
        }
    }

    /// A managed original is always a direct, regular file in Photos/. This
    /// rejects restored paths outside the library and symbolic-link leaves.
    func isManagedPhotoFile(_ url: URL) -> Bool {
        isDirectRegularFile(url, in: photosDirectory)
    }

    /// Validates a not-yet-created destination reserved by the importer or a
    /// recovery transaction. The parent must be the managed Photos/ root.
    func isManagedPhotoDestination(_ url: URL) -> Bool {
        isDirectDestination(url, in: photosDirectory)
    }

    func isDeletionStagingFile(_ url: URL) -> Bool {
        isDirectRegularFile(url, in: deletionStagingDirectory)
    }

    func isDeletionStagingDestination(_ url: URL) -> Bool {
        isDirectDestination(url, in: deletionStagingDirectory)
    }

    private func isDirectRegularFile(_ url: URL, in directory: URL) -> Bool {
        guard isDirectDestination(url, in: directory),
              !isSymbolicLink(url) else {
            return false
        }
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        return values?.isRegularFile == true && values?.isSymbolicLink != true
    }

    private func isDirectDestination(_ url: URL, in directory: URL) -> Bool {
        guard url.isFileURL else { return false }
        let normalized = url.standardizedFileURL
        // Standardize the existing parent independently: Foundation may keep
        // /private/tmp for a not-yet-created leaf but normalize its existing
        // directory to /tmp. Both sides must use the same representation.
        let parent = normalized.deletingLastPathComponent().standardizedFileURL
        let normalizedDirectory = directory.standardizedFileURL
        guard !normalized.lastPathComponent.isEmpty,
              normalized.lastPathComponent != ".",
              normalized.lastPathComponent != "..",
              parent.path.hasPrefix(normalizedDirectory.path + "/") || parent.path == normalizedDirectory.path else {
            return false
        }
        let canonicalRoot = normalizedDirectory.resolvingSymlinksInPath().standardizedFileURL
        let canonicalParent = parent.resolvingSymlinksInPath().standardizedFileURL
        guard canonicalParent.path == canonicalRoot.path || canonicalParent.path.hasPrefix(canonicalRoot.path + "/") else {
            return false
        }
        return !containsSymbolicLink(between: normalizedDirectory, and: parent)
    }

    private func isSymbolicLink(_ url: URL) -> Bool {
        (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) != nil
    }

    private func containsSymbolicLink(between root: URL, and descendant: URL) -> Bool {
        let rootComponents = root.pathComponents
        let descendantComponents = descendant.pathComponents
        guard descendantComponents.starts(with: rootComponents) else { return true }
        var current = URL(fileURLWithPath: root.path, isDirectory: true)
        for component in descendantComponents.dropFirst(rootComponents.count) {
            current.appendPathComponent(component, isDirectory: true)
            if isSymbolicLink(current) { return true }
        }
        return false
    }

    /// 验证 Photos 目录可访问。
    func verifyStorage() -> Bool {
        initializationErrorDescription == nil && FileManager.default.isWritableFile(atPath: photosDirectory.path)
    }

    private func ensureInitialized() throws {
        if let initializationErrorDescription {
            throw PhotoStorageError.initializationFailed(initializationErrorDescription)
        }
    }
}

enum PhotoStorageError: LocalizedError {
    case backupInProgress
    case initializationFailed(String)
    case copyFailed(URL, Error)
    case deleteFailed(URL, Error)
    case invalidManagedPhotoFile(URL)
    case invalidManagedPhotoDestination(URL)
    case invalidDeletionStagingFile(URL)
    case invalidDeletionStagingDestination(URL)

    var errorDescription: String? {
        switch self {
        case .backupInProgress:
            return "The library is being backed up. Please try again when it finishes."
        default:
            return nil
        }
    }
}
