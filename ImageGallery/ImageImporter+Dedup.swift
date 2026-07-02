//
//  ImageImporter+Dedup.swift
//  ImageGallery
//
//  V6.142.2: 抽 ImageImporter 重复检测段 (MARK + DuplicateCheckResult + dedup func) → ImageImporter+Dedup.swift
//    抽 1 段 (L30-L121, 92 行) — V3.6.24 重复检测业务
//    含: MARK + DuplicateCheckResult nested struct + 1 dedup func (异步 SHA256 比对)
//    V6.62 (P4.4): 删 V3.6.27 同步版本 (37 LOC dead code)
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — dedup func 是 ImageImporter 成员方法
//    - Photo @Model (SwiftData) — fileHash 字段
//    - ModelContext (ImageImporter.modelContext) — fetch 现有 photo
//    - CryptoKit.SHA256 (Foundation) — 算新 URL 的 fileHash
//    - importURLs (主 file V6.142.3 抽) — 调 dedup func
//    - ContentViewModel.startImport (Models/ViewModel) — 接 dedup 结果决定 confirm dialog
//

import Foundation
import CryptoKit
import SwiftData

extension ImageImporter {
    // MARK: - V3.6.24 NEW: 重复检测

    /// 重复检测结果（V3.6.24）
    /// 导入前扫现有 photo 的 fileHash + 算新 urls 的 fileHash，返回已存在的 URL
    struct DuplicateCheckResult {
        let existing: [URL]   // 已存在（fileHash 匹配）的源 URL
        let newCount: Int      // 真正新文件的数量
        let totalCount: Int    // 总数

        var hasDuplicates: Bool { !existing.isEmpty }
    }

    /// V3.6.27 NEW: 异步版本（在后台 actor 跑 SHA256，不阻塞 main thread）
    /// - 进度回调 onProgress(current, total) — 算完一张调一次
    /// - onProgress 在 @MainActor 上下文调用（content view 用 await + 闭包自动 MainActor 跳）
    /// V6.62 (P4.4): 删 V3.6.27 同步版本 (37 LOC dead code) — 0 caller since V3.6.27 async 引入
    static func checkDuplicatesAsync(
        newURLs: [URL],
        in modelContext: ModelContext,
        onProgress: @MainActor @Sendable @escaping (Int, Int) -> Void = { _, _ in }
    ) async -> DuplicateCheckResult {
        // 1. 先在主线程拉现有 photo（SwiftData 限制）
        // V6.59 (audit P2.3): 跟 sync 版本同 predicate `fileHash != nil` — 50x+ 提速
        let existingHashes = (try? modelContext.fetch(
            FetchDescriptor<Photo>(predicate: #Predicate { $0.fileHash != nil })
        )) ?? []
        let existingByHash = Dictionary(
            grouping: existingHashes.compactMap { photo -> (String, Photo)? in
                guard let hash = photo.fileHash else { return nil }
                return (hash, photo)
            },
            by: { $0.0 }
        )

        // 2. 后台 actor 算新 urls 的 fileHash（V3.6.27 关键：不阻塞主线程）
        let total = newURLs.count
        var existing: [URL] = []
        var newCount = 0

        await withTaskGroup(of: (Int, URL?, String?).self) { group in
            // 2a. 并发派发所有 hash 任务（actor 隔离 + 并行）
            for (index, url) in newURLs.enumerated() {
                group.addTask(priority: .userInitiated) {
                    let hash = Self.computeFileHashSync(at: url)
                    return (index, url, hash)
                }
            }
            // 2b. 串行收集结果 + 报告进度
            for await (index, url, hash) in group {
                guard let url = url else { continue }
                if let hash = hash, existingByHash[hash] != nil {
                    existing.append(url)
                } else {
                    newCount += 1
                }
                // 报告进度（MainActor）
                await onProgress(index + 1, total)
            }
        }

        return DuplicateCheckResult(
            existing: existing,
            newCount: newCount,
            totalCount: total
        )
    }

    /// 同步算 SHA256（V3.6.24 简单版，不做 actor 隔离）
    /// 复用现有 computeFileHash 逻辑但不需要 Photo context
    /// V6.95.1: 标 nonisolated — ImageImporter 整体 @MainActor, 但此函数只读文件 + SHA256,
    ///   无 actor 状态, 可安全从 withTaskGroup.addTask (脱离主 actor) 调用.
    ///   否则 line ~103 addTask 报 "Main actor-isolated ... cannot be called from outside of the actor"
    private nonisolated static func computeFileHashSync(at url: URL) -> String? {
        var hasher = SHA256()
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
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
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
