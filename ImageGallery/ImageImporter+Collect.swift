//
//  ImageImporter+Collect.swift
//  ImageGallery
//
//  V6.142.4: 抽 ImageImporter 2 collectFiles + computeFileHashAsync → ImageImporter+Collect.swift
//    抽 2 段 (L37-L67 + L69-L92, 共 55 行) — 文件收集 + 异步 hash helper
//    2 collectFiles: V6.09 防 symlink 循环 visited Set
//    computeFileHashAsync: V6.95.0 async 后台 hash, 卸到 Task.detached 不阻塞主线程
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — 2 collectFiles + computeFileHashAsync 是 ImageImporter 成员方法
//    - supportedExtensions (主 file stored property) — collectFiles 用
//    - SHA256 / FileHandle (CryptoKit / Foundation) — computeFileHashAsync 用
//    - importURLs (ImageImporter+Import.swift V6.142.3 抽) — 调 collectFiles
//    - dedup func (ImageImporter+Dedup.swift V6.142.2 抽) — 调 computeFileHashAsync
//      (注: computeFileHashAsync 跟 dedup 强耦合, V6.142.2 抽 dedup 时漏抽, V6.142.4 补抽)
//

import Foundation
import CryptoKit

extension ImageImporter {
    /// 递归收集所有图片文件
    // V6.169.19: private -> internal — 跨 +Import 调 (V6.142.4 抽 file 漏改 access)
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — public API (url:collection) + private visited 上下文 (url:collection:visited), 内部递归 + 防 symlink 循环
    func collectFiles(at url: URL, into collection: inout [URL]) {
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
    // V6.169.19: private static -> internal — 跨 +Import 调 (V6.142.4 抽 file 漏改 access)
    static func computeFileHashAsync(at url: URL) async -> String? {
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
