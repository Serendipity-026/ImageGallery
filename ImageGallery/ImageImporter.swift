//
//  ImageImporter.swift
//  ImageGallery
//
//  图片导入器。把导入逻辑独立出来，支持进度回调。
//

import Foundation
import ImageIO
import CryptoKit
import SwiftData
import os  // V6.22.5: 替 8 个 print, 用 Logger.importer


/// V6.95.0: 标 @MainActor — importURLs 改 async 后, modelContext 操作必须仍在主 actor
@MainActor
struct ImageImporter {
    let modelContext: ModelContext
    /// 导入时自动归入的目标文件夹（nil = 不归类）
    let folder: Folder?
    /// V5.15: 进度回调签名 (current, total, inserted, failureCount)
    ///   current/total 跟踪文件索引（incl. unsupported skip）
    ///   inserted/failureCount 跟踪结果数——UI 显示更准
    var onProgress: ((Int, Int, Int, Int) -> Void)? = nil

    private let supportedExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]


    /// V5.13: 注入 PhotoStorage 便于测试（默认 .shared 向后兼容）
    var storage: PhotoStorage = .shared


    // MARK: - 私有方法

    /// 递归收集所有图片文件
    private func collectFiles(at url: URL, into collection: inout [URL]) {
        // V6.09: 防 symlink 循环——FileManager.enumerator 默认递归 + 本函数又递归,
        //   拖入含 symlink 自身环的文件夹会无限递归栈溢出。用 visited Set 跟踪已访问的
        //   规范化路径 (resolvingSymlinksInPath 解析 symlink), 命中即跳过
        var visited = Set<URL>()
        collectFiles(at: url, into: &collection, visited: &visited)
    }

    private func collectFiles(at url: URL, into collection: inout [URL], visited: inout Set<URL>) {
        let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
        if visited.contains(canonical) { return }
        visited.insert(canonical)

        var isDir: ObjCBool = false
        let isDirectory = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue

        if isDirectory {
            if let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) {
                for case let fileURL as URL in enumerator {
                    collectFiles(at: fileURL, into: &collection, visited: &visited)
                }
            }
        } else if supportedExtensions.contains(url.pathExtension.lowercased()) {
            collection.append(url)
        }
    }

    /// V6.95.0: async 后台 hash — importURLs 走 MainActor (modelContext 限制) 但
    ///   SHA256 大文件读盘计算卸到 Task.detached, 不阻塞主线程
    private static func computeFileHashAsync(at url: URL) async -> String? {
        await Task.detached(priority: .userInitiated) {
            var hasher = SHA256()
            guard let handle = try? FileHandle(forReadingFrom: url) else { return nil as String? }
            defer { try? handle.close() }

            let chunkSize = 1024 * 1024
            while true {
                let chunk: Data?
                if #available(macOS 10.15.4, *) {
                    chunk = try? handle.read(upToCount: chunkSize)
                } else {
                    chunk = handle.readData(ofLength: chunkSize)
                }
                guard let data = chunk, !data.isEmpty else { break }
                hasher.update(data: data)
            }

            let digest = hasher.finalize()
            return digest.map { String(format: "%02x", $0) }.joined() as String?
        }.value
    }
}

// MARK: - V5.13: ImportResult

