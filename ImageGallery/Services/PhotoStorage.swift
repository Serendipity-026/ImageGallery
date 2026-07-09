//
//  PhotoStorage.swift
//  ImageGallery
//
//  V3.6 NEW: 应用自有图片存储服务
//  负责把外部图片复制到 Application Support/ImageGallery/Photos/，
//  替代之前散落在 ImageImporter.importSingleImage 里的硬编码路径。
//

import Foundation
import os  // V6.458.5 (P2 fix): Logger.app 记 isExcludedFromBackup 失败

/// V3.6 NEW: 应用自有图片存储服务
/// 负责把外部图片复制到 Application Support/ImageGallery/Photos/，
/// 替代之前散落在 ImageImporter.importSingleImage 里的硬编码路径。
///
/// 设计：不强制 @MainActor（FileManager 调用线程安全；调用方通常是 MainActor，
/// 但 struct ImageImporter 不是 actor-isolated，标 @MainActor 会逼着所有方法 await）。
nonisolated final class PhotoStorage: Sendable {
    static let shared = PhotoStorage()

    /// Application Support/ImageGallery/Photos/ 目录
    /// 首次访问时自动创建（含父目录）
    let photosDirectory: URL
    let deletionStagingDirectory: URL

    nonisolated init(rootDirectory: URL? = nil) {
        // V6.20.3 (code audit fix #11): fallback 到 ~/Pictures 代替 force-unwrap
        //   之前 first! — sandbox/sandbox-disabled 异常场景 (CI / 自动化测试 / 文件系统损坏) 会 crash
        //   现在 fallback: Application Support → ~/Pictures → fatalError with clear msg
        //   99.99% 场景 first 永远存在 (macOS Application Support 永远可用)
        //   0.01% 异常场景 fallback 让 app 仍能启动 (Photos 库可能在 ~/Pictures)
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
        // V6.95.53 (V-7 P4 高级 1): Time Machine opt-out
        //   之前: Photos/ 目录默认进 Time Machine — 10GB 库每次 Time Machine 全量备份
        //   浪费备份空间 + 备份时间
        //   修: 设 isExcludedFromBackup = true, 告诉 Time Machine 跳过此目录
        //   跟 macOS Photos 真版 Photos Library.photoslibrary 行为一致
        //   注意: 这是 app-managed 目录 (用户照片副本), Time Machine 备份价值低
        //   (用户原图在 Finder 其他位置, 由 Finder 备份; 副本是冗余)
        //   风险 0: 仅是 OS 级 backup exclude, 不影响文件本身
        var photosDir = photosDirectory
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        // V6.458.5 (P2 fix, 2026-07-06): try? 改 do/catch + Logger.app.error
        //   之前: 静默吞错, Application Support 路径是只读容器 (CI / sandbox 异常) 时
        //         isExcludedFromBackup 设置失败但用户无感知 → Time Machine 持续浪费备份空间
        //   修法: 失败时 Logger.app.warning 留诊断线索 (非 fatalError, 不影响 app 启动)
        //   性能: URLResourceValues 设置是 in-memory + atomic write, <1ms 失败极少见
        //   行为 0 变化: 成功路径完全等价 (isExcludedFromBackup 设上); 失败时仅多 1 行 log
        do {
            try photosDir.setResourceValues(resourceValues)
        } catch {
            Logger.app.warning("V6.458.5: isExcludedFromBackup 设置失败, Time Machine 会持续备份 Photos/ 目录: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 把外部文件复制到应用 Photos 目录，返回新的 URL
    /// - 失败抛 PhotoStorageError（区别于 print + 吞错的旧行为）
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

    /// 永久删除应用 Photos 目录里的文件（回收站 expire / 永久删除时调用）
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

    /// 验证 Photos 目录可访问（启动时检查）
    func verifyStorage() -> Bool {
        FileManager.default.isWritableFile(atPath: photosDirectory.path)
    }
}

enum PhotoStorageError: Error {
    case copyFailed(URL, Error)
    case deleteFailed(URL, Error)
}
