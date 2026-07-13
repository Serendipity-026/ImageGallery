//
//  ImageImporter+Dedup.swift
//  ImageGallery
//
//  ImageImporter duplicate detection.
//  Uses existing Photo.fileHash values plus SHA256 hashes for incoming URLs to
//  identify files already present in the library.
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
import CryptoKit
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
        let batchSize = 8
        // 分批 addTask + 每批 drain，限制并发 IO 和 file descriptor 数量。
        // inner batch 8 个，outer batch 3 段并发，总并发上限 24。
        let innerBatches = stride(from: 0, to: newURLs.count, by: batchSize).map { start -> [Int] in
            let end = min(start + batchSize, newURLs.count)
            return Array(start..<end)
        }
        let outerBatches = stride(from: 0, to: innerBatches.count, by: 3).map { start -> [[Int]] in
            let end = min(start + 3, innerBatches.count)
            return Array(innerBatches[start..<end])
        }
        for outerBatch in outerBatches {
            let batchResults: [(Int, URL?, String?)] = await withTaskGroup(of: (Int, URL?, String?).self) { group in
                for innerBatch in outerBatch {
                    for index in innerBatch {
                        let url = newURLs[index]
                        group.addTask(priority: .userInitiated) {
                            let hash = Self.computeFileHashSync(at: url)
                            return (index, url, hash)
                        }
                    }
                }
                var results: [(Int, URL?, String?)] = []
                for await result in group {
                    results.append(result)
                }
                return results
            }
            // TaskGroup 完成顺序不保证；按 index 排序后再报告进度。
            let sorted = batchResults.sorted { $0.0 < $1.0 }
            for (index, url, hash) in sorted {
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

    /// 同步算 SHA256，不做 actor 隔离。
    /// 复用现有 computeFileHash 逻辑但不需要 Photo context
    /// 4MB chunk + 预分配 buffer 复用，减少大文件 hash 的 syscall 和 Data 分配。
    private nonisolated static func computeFileHashSync(at url: URL) -> String? {
        var hasher = SHA256()
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        // 4MB chunk + 预分配 buffer 复用。
        let chunkSize = 4 * 1024 * 1024
        var buffer = Data(capacity: chunkSize)
        while true {
            // access-scan: ignore nonisolated_member_access Data 是 Sendable；复用 buffer。
            buffer.removeAll(keepingCapacity: true)
            if #available(macOS 10.15.4, *) {
                guard let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty else { break }
                // access-scan: ignore nonisolated_member_access Data 是 Sendable；复用 buffer。
                buffer.append(chunk)
            } else {
                let chunk = handle.readData(ofLength: chunkSize)
                guard !chunk.isEmpty else { break }
                // access-scan: ignore nonisolated_member_access Data 是 Sendable；复用 buffer。
                buffer.append(chunk)
            }
            hasher.update(data: buffer)
        }

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
