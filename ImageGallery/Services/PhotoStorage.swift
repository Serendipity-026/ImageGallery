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
        try? FileManager.default.createDirectory(
            at: photosDirectory, withIntermediateDirectories: true
        )
        try? FileManager.default.createDirectory(
            at: deletionStagingDirectory, withIntermediateDirectories: true
        )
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
            Logger.app.warning("无法启用 \(label, privacy: .public) 备份: \(error.localizedDescription, privacy: .public)")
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
        try FileManager.default.createDirectory(
            at: photosDirectory, withIntermediateDirectories: true
        )
        let uniqueName = "\(UUID().uuidString)_\(sourceURL.lastPathComponent)"
        return photosDirectory.appendingPathComponent(uniqueName)
    }

    /// Copies an import source to a previously journaled managed destination.
    func copyImportFile(from sourceURL: URL, to destURL: URL) throws {
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        } catch {
            throw PhotoStorageError.copyFailed(sourceURL, error)
        }
    }

    /// 永久删除应用 Photos 目录里的文件。
    func delete(photoURL: URL) throws {
        do {
            try FileManager.default.removeItem(at: photoURL)
        } catch {
            throw PhotoStorageError.deleteFailed(photoURL, error)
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
        try FileManager.default.createDirectory(
            at: deletionStagingDirectory,
            withIntermediateDirectories: true
        )
        return deletionStagingDirectory
            .appendingPathComponent("\(UUID().uuidString)_\(photoURL.lastPathComponent)")
    }

    /// Moves a file to an already-reserved staging path.
    func stageForDeletion(photoURL: URL, to stagedURL: URL) throws -> URL {
        do {
            try FileManager.default.moveItem(at: photoURL, to: stagedURL)
            return stagedURL
        } catch {
            throw PhotoStorageError.deleteFailed(photoURL, error)
        }
    }

    func restoreStagedDeletion(from stagedURL: URL, to originalURL: URL) throws {
        try FileManager.default.moveItem(at: stagedURL, to: originalURL)
    }

    func commitStagedDeletion(at stagedURL: URL) throws {
        try FileManager.default.removeItem(at: stagedURL)
    }

    /// 验证 Photos 目录可访问。
    func verifyStorage() -> Bool {
        FileManager.default.isWritableFile(atPath: photosDirectory.path)
    }
}

enum PhotoStorageError: Error {
    case copyFailed(URL, Error)
    case deleteFailed(URL, Error)
}
