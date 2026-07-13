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
    static let shared = PhotoStorage()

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
        // Imported files are app-managed copies, so keep this directory out of
        // Time Machine backups.
        var photosDir = photosDirectory
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        do {
            try photosDir.setResourceValues(resourceValues)
        } catch {
            Logger.app.warning("isExcludedFromBackup 设置失败, Time Machine 会持续备份 Photos/ 目录: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 把外部文件复制到应用 Photos 目录，返回新的 URL。
    /// - 命名规则：`{UUID}_{原文件名}` 避免冲突
    @discardableResult
    func importFile(from sourceURL: URL) throws -> URL {
        try FileManager.default.createDirectory(
            at: photosDirectory, withIntermediateDirectories: true
        )
        let uniqueName = "\(UUID().uuidString)_\(sourceURL.lastPathComponent)"
        let destURL = photosDirectory.appendingPathComponent(uniqueName)
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            return destURL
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
        try FileManager.default.createDirectory(
            at: deletionStagingDirectory,
            withIntermediateDirectories: true
        )
        let stagedURL = deletionStagingDirectory
            .appendingPathComponent("\(UUID().uuidString)_\(photoURL.lastPathComponent)")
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
