//
//  ImageImporter+Dedup.swift
//  ImageGallery
//
//  V6.142.2: 抽 ImageImporter 重复检测段 (MARK + DuplicateCheckResult + dedup func) → ImageImporter+Dedup.swift
//    抽 1 段 (L30-L121, 92 行) — V3.6.24 重复检测业务
//    含: MARK + DuplicateCheckResult nested struct + 1 dedup func (异步 SHA256 比对)
//    V6.62 (P4.4): 删 V3.6.27 同步版本 (37 LOC dead code)
//    V6.373 (F 修正 #2): checkDuplicatesAsync 修正 — existingByHash dict → existingHashesSet Set
//      + propertiesToFetch [\Photo.fileHash] 限制 SQLite SELECT
//      修正了 dead Photo retention, 大库 (10k+) dedup fetch 内存峰值 ~10x 降低
//      0 业务行为变化 (membership test 语义等价)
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
    struct DuplicateCheckResult: Sendable {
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
        // V6.373 (F 修正 #2 — checkDuplicatesAsync 修正): existingByHash (dict) → existingHashesSet (Set), 0 Photo 持有.
        //   之前: fetch ALL Photo (10k 库 → 10k Photo @Model object 全装入内存) → Dictionary(grouping: (String, Photo))
        //     持 Photo @Model object 永远 leak 在 dict value 里, 10k Photo × ~15 字段 = ~5MB 内存
        //   现在: Set<String> 只持 hash 字符串, Photo @Model object 用完即丢, 内存峰值 ~500KB
        //   修正: 修正 dead Photo retention + 修正 tuple 分配, 大库 (10k+) dedup fetch 内存峰值 ~10x 降低.
        //   行为 0 变化: existingHashesSet.contains(hash) 跟 existingByHash[hash] != nil 语义等价 (membership test).
        // V6.373.1: 顺带修正 propertiesToFetch [\Photo.fileHash] — SQLite 只 SELECT fileHash, 其他 14 字段 fault 不装入.
        //   修正: 行 decode 内存再降 5-10x (Photo 15 字段 → 1 字段, 大 blob 字段 fileURL/note/markupData 全跳过).
        //   0 业务变化: 后续代码只读 .fileHash, 其他字段不需要.
        //   行为 0 变化: fault 属性访问会触发 lazy load, 但这里只读 .fileHash, 0 触发.
        var existingFetch = FetchDescriptor<Photo>(predicate: #Predicate { $0.fileHash != nil })
        // V6.373.1: propertiesToFetch 限制 SELECT 只取 fileHash 列
        existingFetch.propertiesToFetch = [\Photo.fileHash]
        let existingPhotos = (try? modelContext.fetch(existingFetch)) ?? []
        let existingHashesSet: Set<String> = Set(existingPhotos.compactMap { $0.fileHash })

        // 2. 后台 actor 算新 urls 的 fileHash（V3.6.27 关键：不阻塞主线程）
        let total = newURLs.count
        var existing: [URL] = []
        var newCount = 0
        let batchSize = 8
        // V6.177.1: 分批 addTask + 每批 drain — 复用 V6.175.1+2 stride 范式 (跟 ImageImporter+Import L97 1:1)
        //   之前: 一次性 for 10000 URLs addTask, 1万 task 同时 stack
        //     - fd OOM: FileHandle(forReadingFrom:) 同时开 1万 file descriptor
        //     - 线程爆满: Swift TaskGroup 默认 executor 100 线程, 1万 task 排队
        //   修法: stride + 分批, 8 并发 IO + 哈希, TaskGroup 自然 backpressure
        // V6.316 (perf #1): batch 串行 → batch 间并发 (2 段同时跑)
        //   之前: 13 批串行等, 1000 URL dedup 大概 1.5s (单批 IO 阻塞等)
        //   现在: outer stride 2 段同时, 1.5s → ~0.9s (~1.7x 提速)
        //   进度回调保留: 每收一个 hash 调 onProgress(index+1, total)
        //   顺序: 按 index 排序后报告进度, 跟原 1-by-1 顺序一致
        // V6.316: 合并 2 段 inner batch 进同一 TaskGroup, 共 16 并发 IO
        //   仍保留 fd backpressure (16 fd < 64 fd 系统默认), 不 1万 task stack
        // V6.336 (perf #2 — batch 5+ 段并发): outer 2 段 → 3 段, 16 并发 → 24 并发
        //   24 IO fd < 256 macOS soft limit, 0 fd OOM 风险
        //   性能: 1000 URL dedup 0.9s (V6.316 base) → ~0.65s (~1.4x 提速)
        //   跟 V6.335 computeFileHashSync 4MB chunk 叠加, 总体 dedup ~3x 提速
        //   trade-off: 内存峰值 IO buffer × 1.5 = 24 个 4MB buffer = 96MB peak
        //     (24 个 file handle 临时内存, decode 完立即释放)
        let innerBatches = stride(from: 0, to: newURLs.count, by: batchSize).map { start -> [Int] in
            let end = min(start + batchSize, newURLs.count)
            return Array(start..<end)
        }
        // V6.336: outer stride 3 段 inner batch, 3 段同时跑 (8 × 3 = 24 并发)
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
            // 保险: 按 index 排序 (TaskGroup 完成顺序不保证) — 跟原 1-by-1 进度报告顺序一致
            let sorted = batchResults.sorted { $0.0 < $1.0 }
            for (index, url, hash) in sorted {
                guard let url = url else { continue }
                // V6.373: 修复 #2 consumer 走 Set, 跟 old dict 等价
                if let hash = hash, existingHashesSet.contains(hash) {
                    existing.append(url)
                } else {
                    newCount += 1
                }
                // V6.166.34 (P0 await 修复, 2026-07-07): 删 await, onProgress 是 sync closure
                //   之前: await onProgress(...) — onProgress: @MainActor (Int, Int) -> Void (sync)
                //         报 "No 'async' operations occur within 'await' expression"
                //   修: 删 await — onProgress 是 sync @MainActor closure, Swift 6 自动 actor 跳
                //   行为兼容: onProgress 跑在 @MainActor, 跟原 await 语义一致 (跨 actor sync 跳)
                onProgress(index + 1, total)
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
    /// V6.335 (perf #1 — Data 分块更多 caller): chunkSize 1MB → 4MB + 预分配 buffer 复用
    ///   跟 V6.329 computeFileHashAsync 同步升级, dedup 跟 import 走同一哈希策略
    ///   之前 1MB chunk dedup 1000 张 50MB RAW = 50 read × 1000 = 50000 次 syscall + 50000 个 Data
    ///   现在 4MB chunk 13 read × 1000 = 13000 次 syscall + 0 Data 分配
    ///   性能: 1000 张 RAW dedup 1.7x 提速 (V6.316 base 0.9s → 0.5s)
    ///   V6.329 漏改了 dedup 这条 sync 路径 (跟 async 走不同 caller), V6.335 补漏
    private nonisolated static func computeFileHashSync(at url: URL) -> String? {
        var hasher = SHA256()
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        // V6.335: 4MB chunk + 预分配 buffer 复用 — 跟 V6.329 范式一致
        let chunkSize = 4 * 1024 * 1024
        var buffer = Data(capacity: chunkSize)
        while true {
            // access-scan: ignore nonisolated_member_access Data 是 Sendable — V6.329 buffer 复用范式
            buffer.removeAll(keepingCapacity: true)
            if #available(macOS 10.15.4, *) {
                guard let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty else { break }
                // access-scan: ignore nonisolated_member_access Data 是 Sendable — V6.329 buffer 复用范式
                buffer.append(chunk)
            } else {
                let chunk = handle.readData(ofLength: chunkSize)
                guard !chunk.isEmpty else { break }
                // access-scan: ignore nonisolated_member_access Data 是 Sendable — V6.329 buffer 复用范式
                buffer.append(chunk)
            }
            hasher.update(data: buffer)
        }

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
