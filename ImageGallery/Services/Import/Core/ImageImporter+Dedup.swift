//
//  ImageImporter+Dedup.swift
//  ImageGallery
//
//  ImageImporter duplicate detection.
//  Uses existing Photo.fileHash values plus SHA256 hashes for incoming URLs to
//  identify files already present in the library. Hashing itself lives in
//  ImageImporter+Collect.swift so duplicate checks and imports share one loop.
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — dedup func 是 ImageImporter 成员方法
//    - Photo @Model (SwiftData) — fileHash 字段
//    - ModelContext (ImageImporter.modelContext) — fetch 现有 photo
//    - CryptoKit.SHA256 (Foundation) — 算新 URL 的 fileHash
//    - importURLs — 调 dedup func
//    - ContentViewModel.startImport (Models/ViewModel) — 接 dedup 结果决定 confirm dialog
//

import Foundation
import SwiftData

extension ImageImporter {
    // MARK: - 重复检测

    /// 重复检测结果。
    /// 导入前扫现有 photo 的 fileHash + 算新 urls 的 fileHash，返回已存在的 URL
    struct DuplicateCheckResult: Sendable {
        let existing: [URL]   // 已存在（fileHash 匹配）的源 URL
        let newCount: Int      // 真正新文件的数量
        let totalCount: Int    // 总数

        var hasDuplicates: Bool { !existing.isEmpty }
    }

    /// 异步重复检测，在后台 actor 跑 SHA256，不阻塞 main thread。
    /// - 进度回调 onProgress(current, total) — 算完一张调一次
    /// - onProgress 在 @MainActor 上下文调用（content view 用 await + 闭包自动 MainActor 跳）
    static func checkDuplicatesAsync(
        newURLs: [URL],
        in modelContext: ModelContext,
        onProgress: @MainActor @Sendable @escaping (Int, Int) -> Void = { _, _ in }
    ) async -> DuplicateCheckResult {
        // 1. 先在主线程拉现有 fileHash（SwiftData 限制）。
        // 只 fetch fileHash 列，避免把 Photo 对象和无关字段装入内存。
        var existingFetch = FetchDescriptor<Photo>(predicate: #Predicate { $0.fileHash != nil })
        existingFetch.propertiesToFetch = [\Photo.fileHash]
        let existingPhotos = (try? modelContext.fetch(existingFetch)) ?? []
        let existingHashesSet: Set<String> = Set(existingPhotos.compactMap { $0.fileHash })

        // 2. 后台 actor 算新 urls 的 fileHash，不阻塞主线程。
        let total = newURLs.count
        var existing: [URL] = []
        var newCount = 0
        for outerBatch in Self.hashBatches(for: newURLs.count) {
            if Task.isCancelled { break }
            let batchResults = await Self.hashBatch(newURLs: newURLs, outerBatch: outerBatch)
            // TaskGroup 完成顺序不保证；按 index 排序后再报告进度。
            for (index, url, hash) in batchResults.sorted(by: { $0.0 < $1.0 }) {
                guard let url = url else { continue }
                if let hash = hash, existingHashesSet.contains(hash) {
                    existing.append(url)
                } else {
                    newCount += 1
                }
                // onProgress 是 sync @MainActor closure。
                onProgress(index + 1, total)
            }
        }

        return DuplicateCheckResult(
            existing: existing,
            newCount: newCount,
            totalCount: total
        )
    }

    /// 分批 addTask + 每批 drain，限制并发 IO 和 file descriptor 数量。
    /// inner batch 8 个，outer batch 3 段并发，总并发上限 24。
    private static func hashBatches(for count: Int) -> [[[Int]]] {
        let batchSize = 8
        let innerBatches = stride(from: 0, to: count, by: batchSize).map { start -> [Int] in
            let end = min(start + batchSize, count)
            return Array(start..<end)
        }
        return stride(from: 0, to: innerBatches.count, by: 3).map { start -> [[Int]] in
            let end = min(start + 3, innerBatches.count)
            return Array(innerBatches[start..<end])
        }
    }

    private static func hashBatch(
        newURLs: [URL],
        outerBatch: [[Int]]
    ) async -> [(Int, URL?, String?)] {
        let units = outerBatch.flatMap { $0 }.map { ($0, newURLs[$0]) }
        return await withTaskGroup(of: (Int, URL?, String?).self) { group in
            for (index, url) in units {
                group.addTask(priority: .userInitiated) {
                    let hash = Self.fileHash(at: url)
                    return (index, url, hash)
                }
            }
            var results: [(Int, URL?, String?)] = []
            for await result in group {
                results.append(result)
            }
            return results
        }
    }
}
