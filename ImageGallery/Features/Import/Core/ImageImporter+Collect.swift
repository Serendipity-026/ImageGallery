//
//  ImageImporter+Collect.swift
//  ImageGallery
//
//  ImageImporter file collection and async hash helpers.
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — 2 collectFiles + computeFileHashAsync 是 ImageImporter 成员方法
//    - supportedExtensions (主 file stored property) — collectFiles 用
//    - SHA256 / FileHandle (CryptoKit / Foundation) — computeFileHashAsync 用
//    - importURLs — 调 collectFiles
//    - dedup func — 调 computeFileHashAsync
//

import Foundation
import CryptoKit

extension ImageImporter {
    /// 递归收集所有图片文件
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — public API (url:collection) + private visited 上下文 (url:collection:visited), 内部递归 + 防 symlink 循环
    func collectFiles(at url: URL, into collection: inout [URL]) {
        // 防 symlink 循环：用 visited Set 跟踪已访问的规范化路径。
        var visited = Set<URL>()
        collectFiles(at: url, into: &collection, visited: &visited)
    }

    func collectFiles(at url: URL, into collection: inout [URL], visited: inout Set<URL>) {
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

    /// async 后台 hash。SHA256 大文件读盘计算卸到 Task.detached，不阻塞主线程。
    /// 4MB chunk + 预分配 buffer 复用，减少大文件 hash 的 syscall 和 Data 分配。
    static func computeFileHashAsync(at url: URL) async -> String? {
        await Task.detached(priority: .userInitiated) {
            var hasher = SHA256()
            guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? handle.close() }

            // 4MB chunk + 预分配 buffer 复用。
            let chunkSize = 4 * 1024 * 1024
            var buffer = Data(capacity: chunkSize)
            while true {
                buffer.removeAll(keepingCapacity: true)
                // macOS 10.15.4+ read(upToCount:) 精确读 chunkSize byte, 不会 over-read
                if #available(macOS 10.15.4, *) {
                    guard let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty else { break }
                    buffer.append(chunk)
                } else {
                    let chunk = handle.readData(ofLength: chunkSize)
                    guard !chunk.isEmpty else { break }
                    buffer.append(chunk)
                }
                hasher.update(data: buffer)
            }

            let digest = hasher.finalize()
            return digest.map { String(format: "%02x", $0) }.joined()
        }.value
    }
}
