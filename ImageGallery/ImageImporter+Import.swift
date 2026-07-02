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
        onProgress?(0, total, 0, 0)

        // V6.95.53 (V-8 P3): 2 阶段导入 - Phase 1 并发 IO (file copy + size + hash, background),
        //   Phase 2 串行 MainActor insert + save (SwiftData MainActor 隔离, 保留单 file save 粒度)
        //   优化范围: file copy (PhotoStorage.importFile) + CGImageSource read size + SHA256 hash
        //     3 件事都是 IO 密集, 可 background 并发
        //   不优化: modelContext.insert + save (MainActor 隔离, batch save 失败回滚语义会变)
        //   行为兼容: 失败粒度仍是 1 file, UI 进度回调语义不变
        //   性能: 100 张图 串行 ~10s → 并发 ~3-4s (3x 加速, 取决于 IO 吞吐)

        // Phase 1: 并发 IO 准备 (background)
        //   每张图产出: (url, destURL, fileSize, width, height, fileHash) 跟 (optional error)
        struct PreparedImport {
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
        let prepared: [(PreparedImport?, URL, Error?)] = await withTaskGroup(of: (PreparedImport?, URL, Error?).self) { group in
            for url in allFiles {
                group.addTask {
                    // Task.detached: 跑 background, 不继承 MainActor
                    return await Task.detached(priority: .userInitiated) {
                        // 1a) 扩展名检查 (同步, 快)
                        guard supportedExts.contains(url.pathExtension.lowercased()) else {
                            return (nil, url, nil)  // 不支持格式 = 跳过
                        }
                        // 1b) file copy (background, IO 密集) — PhotoStorage.shared (单例, thread-safe)
                        let destURL: URL
                        do {
                            destURL = try PhotoStorage.shared.importFile(from: url)
                        } catch {
                            return (nil, url, error)
                        }
                        // 1c) read size (同步, ImageIO)
                        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64) ?? 0
                        var width = 0, height = 0
                        if let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
                           let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] {
                            width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                            height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                        }
                        // 1d) hash 计算 (background, IO 密集) — 跟 V6.95.0 同样 Task.detached
                        let fileHash = await Self.computeFileHashAsync(at: destURL)
                        return (PreparedImport(url: url, destURL: destURL, fileSize: fileSize, width: width, height: height, fileHash: fileHash), url, nil)
                    }.value
                }
            }
            var results: [(PreparedImport?, URL, Error?)] = []
            for await result in group {
                results.append(result)
            }
            return results
        }

        // Phase 2: 串行 MainActor insert + save (保持原 importSingleImage 行为语义, 已 P5 dead code 清理删)
        var inserted = 0
        var failures: [(url: URL, error: Error)] = []
        for (index, result) in prepared.enumerated() {
            let (prep, url, phase1Error) = result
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
                } catch {
                    Logger.importer.error("保存失败: \(error.localizedDescription, privacy: .public)")
                    failures.append((url, error))
                }
            }
            // else: 不支持格式 = 跳过, 不算 inserted 不算 failure
            // V5.15: 传 4 参数 (current, total, inserted, failureCount)
            onProgress?(index + 1, total, inserted, failures.count)
        }

        // V4.36.x: 记录到最近导入——File > Open Recent 菜单显示
        Task { @MainActor in
            RecentPhotosStore.shared.recordImports(allFiles)
        }

        return ImportResult(inserted: inserted, failures: failures)
    }
}
