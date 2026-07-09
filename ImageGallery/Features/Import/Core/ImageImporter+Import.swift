//
//  ImageImporter+Import.swift
//  ImageGallery
//
//  V6.142.3: 抽 ImageImporter importURLs func → ImageImporter+Import.swift
//    抽 1 段 (L34-L161, 128 行) — 主导入函数
//    V5.13: 返回 ImportResult——inserted 数 + failures
//    V6.95.0: 改 async — 之前同步, SHA256 大文件 (RAW 50MB+) 卡主线程 100ms-1s
//      整个 importURLs 走 MainActor (modelContext 限制), 但 SHA256 计算卸到 background
//    V5.15: 传 4 参数 (current, total, inserted, failureCount) 进度回调
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — importURLs 是 ImageImporter 成员方法
//    - ImportProgress (ImageImporter+Types.swift V6.142.1 抽) — onProgress 4 参数同 (current, total, inserted, failureCount)
//    - ImportResult (ImageImporter+Types.swift V6.142.1 抽) — 返回
//    - DuplicateCheckResult (ImageImporter+Dedup.swift V6.142.2 抽) — findDuplicates 调
//    - collectFiles (ImageImporter+Collect.swift V6.142.4 抽) — 递归文件夹
//    - PhotoStorage (storage stored property) — importSingleImage 调
//    - ModelContext (modelContext stored property) — save 调
//    - Photo @Model (SwiftData) — insert
//    - ContentView / ContentViewModel.startImport (主调用方)
//

import Foundation

// V6.166.34.4: nonisolated background logger — Logger.importer 在 @MainActor struct scope 被推断成 main-actor isolated
//   Swift 6 严格模式: "Main actor-isolated static property 'importer' cannot be accessed from outside of the actor"
//   修: 加 fileprivate nonisolated static logger, 专供 TaskGroup closure 用
//   0 行为变化: subsystem + category 都跟原 Logger.importer 一致
//   (跟 PhotoDetailViewModel.swift:204 backgroundImageIOLogger 同 pattern)

import ImageIO
import CryptoKit
import SwiftData
import os

extension ImageImporter {
    /// 导入一组 URL，自动处理文件和文件夹
    /// V5.13: 返回 ImportResult——inserted 数 + failures [(URL, Error)]，调用方接 toast
    /// V6.95.0: 改 async — 之前同步, SHA256 大文件 (RAW 50MB+) 卡主线程 100ms-1s
    ///   整个 importURLs 走 MainActor (modelContext 限制), 但 SHA256 计算卸到 background
    ///   SwiftData save 仍在主线程, hash 计算不阻塞 UI.
    @discardableResult
    func importURLs(_ urls: [URL]) async -> ImportResult {
        // V6.285 (P0 真 bug 诊断): 入口 log — 让用户跑 import 后, console filter V6.285 看到 importURLs 入口
        //   上一行: importPhotos 入口 log, 见到这一行 → Phase 1 IO 启动; 见到不 → 之前某步静默 return (modelContext=nil 等)
        // V6.22.5: 替 print → Logger.importer (8 个 print 全替换)
        //   .debug 级 (默认不显示, 只有 Console.app 启用 Info 才出)
        Logger.importer.debug("importURLs 收到 \(urls.count, privacy: .public) 个 URL")
        for url in urls {
            Logger.importer.debug("  - \(url.path, privacy: .public)")
        }

        // 1. 先收集所有要导入的文件（递归文件夹）
        var allFiles: [URL] = []
        for url in urls {
            collectFiles(at: url, into: &allFiles)
        }

        Logger.importer.debug("展开后共 \(allFiles.count, privacy: .public) 个文件")

        let total = allFiles.count
        onProgress?(0, total, 0, 0, allFiles.first)

        // V6.95.53 (V-8 P3): 2 阶段导入 - Phase 1 并发 IO (file copy + size + hash, background),
        //   Phase 2 串行 MainActor insert + save (SwiftData MainActor 隔离, 保留单 file save 粒度)
        //   优化范围: file copy (PhotoStorage.importFile) + CGImageSource read size + SHA256 hash
        //     3 件事都是 IO 密集, 可 background 并发
        //   不优化: modelContext.insert + save (MainActor 隔离, batch save 失败回滚语义会变)
        //   行为兼容: 失败粒度仍是 1 file, UI 进度回调语义不变
        //   性能: 100 张图 串行 ~10s → 并发 ~3-4s (3x 加速, 取决于 IO 吞吐)

        // Phase 1: 并发 IO 准备 (background)
        //   每张图产出: (url, destURL, fileSize, width, height, fileHash) 跟 (optional error)
        struct PreparedImport: Sendable {
            let url: URL
            let destURL: URL
            let fileSize: Int64
            let width: Int
            let height: Int
            let fileHash: String?
        }
        // V6.95.53 (V-8 P3): Phase 1 并发 IO — Task.detached 才能 background, 否则被 MainActor 串行化
        //   importURLs 是 @MainActor, TaskGroup child 默认继承 parent actor (MainActor)
        //   addTask 闭包要明确 Task.detached 才能跑在 global executor
        //   detached 任务不能调 modelContext (MainActor 隔离), 所以只做 IO (file copy + read size + hash)
        //   Phase 2 串行 insert + save 保留 MainActor 隔离 (保持原 importSingleImage 行为语义 — 已 P5 dead code 清理删)
        let supportedExts = supportedExtensions  // capture for detached closure
        // V6.175.1 + V6.175.2: Phase 1 TaskGroup 修 2 个 bug
        //   V6.175.1 (P0 真 bug): 限并发 — 10000 张导入同时启 10000 Task.detached 资源耗尽
        //     修法: 分批 addTask + 每批 drain — TaskGroup 自然 backpressure (drain 完才 addTask 下一批)
        //     batchSize=8 = 跟 macOS Photos 导入 IO 平衡 (IO 8 并发 + CPU 哈希 ≈ macOS optimal)
        //     之前 V6.95.53 设计就错了 — group.addTask 没人限, 10000 张全 stack, 文件句柄 OOM
        //   V6.175.2 (P0 真 bug): 保留 allFiles 顺序 — 之前 TaskGroup 收集顺序 = 完成顺序 ≠ allFiles 顺序
        //     onProgress(index+1, total, ...) 跟实际 allFiles 顺序不对应, 用户看到 "1/100" 可能是第 50 个 file
        //     修法: addTask 时 wrap (index, url), group 收集后按 index 排序, Phase 2 用 index 调 progress
        //     Phase 2 batch insert + per-photo onProgress (跟原 语义一致, 顺序修了)
        //   性能: 跟 V6.95.53 Phase 1 并发 持平 (8 并发 IO + 哈希), 0 regression
        let batchSize = 8
        // V6.175.2: 返回 (index, prep, url, error) — index 保留 allFiles 顺序
        var prepared: [(Int, PreparedImport?, URL, Error?)] = []
        // V6.175.1: 分批 addTask + 每批 drain — TaskGroup 自然 backpressure
        //   stride 模式: 0, 8, 16, ... 每批 8 张, drain 完才进下一批
        //   Swift 标准库无 Array.chunks, 用 stride(from:to:by:) + prefix
        for batchStart in stride(from: 0, to: allFiles.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, allFiles.count)
            let batchResults: [(Int, PreparedImport?, URL, Error?)] = await withTaskGroup(of: (Int, PreparedImport?, URL, Error?).self) { group in
                for index in batchStart..<batchEnd {
                    let url = allFiles[index]
                    // V6.175.2: index 是 allFiles 全局 index (batchStart..<batchEnd 跨 batch 累加)
                    group.addTask {
                        // V6.284 (P0 真 bug fix): 删 Task.detached 嵌套
                        //   group.addTask 闭包本身已在 TaskGroup background context
                        //   之前 V6.95.53: return await Task.detached(...).value — 嵌套 await 是冗余
                        //     在某些 import 路径下 hang 不返回, Phase 2 不跑, 用户看到 "无反应"
                        //   修: 直接 await Self.computeFileHashAsync (background 上下文继承 TaskGroup)
                        //   1a) 扩展名检查 (同步, 快)
                        guard supportedExts.contains(url.pathExtension.lowercased()) else {
                            return (index, nil, url, nil)  // 不支持格式 = 跳过
                        }
                        // 1b) file copy (background, IO 密集) — PhotoStorage.shared (单例, thread-safe)
                        let destURL: URL
                        do {
                            destURL = try PhotoStorage.shared.importFile(from: url)
                        } catch {
                            return (index, nil, url, error)
                        }
                        // 1c) read size (同步, ImageIO)
                        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64) ?? 0
                        var width = 0, height = 0
                        // V6.458.6 (P3 fix, 2026-07-06): ImageIO 解析失败时记 url
                        //   之前: silent skip, photo 仍 insert 但 width=0/height=0 → UI 显示空白 cell
                        //   修法: 失败时 Logger.importer.error, 保持 width/height=0 但留诊断线索
                        //   跟 ImageLoader/PhotoDetailViewModel 同 pattern, 三处 guard 全部加 log
                        if let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
                           let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] {
                            width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                            height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                        } else {
                            // CGImageSource 失败或 properties 解析失败, width/height 留 0
                            backgroundImporterLogger.error("ImageImporter.importURLs: CGImageSource 解析失败 (width/height=0), url=\(url.lastPathComponent, privacy: .public) dest=\(destURL.path, privacy: .public)")
                        }
                        // 1d) hash 计算 (background, IO 密集) — 跟 V6.95.0 同样 TaskGroup 上下文
                        let fileHash = await Self.computeFileHashAsync(at: destURL)
                        return (index, PreparedImport(url: url, destURL: destURL, fileSize: fileSize, width: width, height: height, fileHash: fileHash), url, nil)
                    }
                }
                var results: [(Int, PreparedImport?, URL, Error?)] = []
                for await result in group {
                    results.append(result)
                }
                return results
            }
            prepared.append(contentsOf: batchResults)
        }
        // V6.175.2: 按 index 排序 — 恢复 allFiles 顺序 (保险, batch 顺序累加 + 单批内顺序累加理论上已 allFiles 序)
        prepared.sort { $0.0 < $1.0 }

        // Phase 2: 串行 MainActor insert + save (保持原 importSingleImage 行为语义, 已 P5 dead code 清理删)
        // V6.175.2: prepared 拆 (index, prep, url, error) — index 是 allFiles 全局 index, onProgress 对应
        var inserted = 0
        var importedURLs: [URL] = []
        var skippedURLs: [URL] = []
        var failures: [(url: URL, error: Error)] = []
        for (index, prep, url, phase1Error) in prepared {
            if let error = phase1Error {
                // Phase 1 IO 失败 (file copy 失败)
                Logger.importer.error("复制失败: \(url.lastPathComponent, privacy: .public) - \(error.localizedDescription, privacy: .public)")
                failures.append((url, error))
            } else if let prep = prep {
                // Phase 1 成功, Phase 2 插 photo + save
                let photo = Photo(
                    filename: url.lastPathComponent,
                    fileURL: prep.destURL,
                    fileSize: prep.fileSize,
                    width: prep.width,
                    height: prep.height
                )
                photo.folder = folder
                photo.fileHash = prep.fileHash
                modelContext.insert(photo)
                do {
                    try modelContext.save()
                    Logger.importer.info("已导入: \(url.lastPathComponent, privacy: .public)")
                    inserted += 1
                    importedURLs.append(url)
                } catch {
                    Logger.importer.error("保存失败: \(error.localizedDescription, privacy: .public)")
                    failures.append((url, error))
                }
            } else {
                skippedURLs.append(url)
            }
            // else: 不支持格式 = 跳过, 不算 inserted 不算 failure
            // V5.15: 传 4 参数 (current, total, inserted, failureCount)
            onProgress?(index + 1, total, inserted, failures.count, url)
        }

        // V4.36.x: 记录到最近导入——File > Open Recent 菜单显示
        Task { @MainActor in
            RecentPhotosStore.shared.recordImports(allFiles)
        }

        return ImportResult(
            inserted: inserted,
            failures: failures,
            importedURLs: importedURLs,
            skippedURLs: skippedURLs
        )
    }
}


// V6.166.34.4: file-private nonisolated background logger
//   跟 PhotoDetailViewModel.swift backgroundImageIOLogger 同 pattern
//   TaskGroup closure 内 Logger.importer 触发 main-actor isolation 错
//   用 background 版, subsystem + category 都跟原 Logger.importer 一致
// V6.460+ 收口 (2026-07-07): 改读 Log.subsystem (nonisolated static let), 不再 hardcode 字符串
//   防止跟 Log.swift 单一真相源 / PRODUCT_BUNDLE_IDENTIFIER 脱节
fileprivate nonisolated let backgroundImporterLogger = Logger(subsystem: Log.subsystem, category: "importer")
