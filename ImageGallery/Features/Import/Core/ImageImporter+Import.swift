//
//  ImageImporter+Import.swift
//  ImageGallery
//
//  ImageImporter import pipeline.
//  Imports run as background IO preparation followed by MainActor SwiftData
//  insert/save work so hashing and file reads do not block the UI.
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — importURLs 是 ImageImporter 成员方法
//    - ImportProgress — onProgress 参数同 (current, total, inserted, failureCount)
//    - ImportResult — 返回
//    - DuplicateCheckResult — findDuplicates 调
//    - collectFiles — 递归文件夹
//    - PhotoStorage (storage stored property) — importSingleImage 调
//    - ModelContext (modelContext stored property) — save 调
//    - Photo @Model (SwiftData) — insert
//    - ContentView / ContentViewModel.startImport (主调用方)
//

import Foundation

// Logger.importer 在 @MainActor struct scope 会被推断成 main-actor isolated。
// TaskGroup closure 使用文件级 nonisolated logger。

import ImageIO
import CryptoKit
import SwiftData
import os

extension ImageImporter {
    /// 导入一组 URL，自动处理文件和文件夹
    /// 返回 ImportResult。SwiftData save 仍在主线程，hash 计算不阻塞 UI。
    @discardableResult
    func importURLs(_ urls: [URL]) async -> ImportResult {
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

        // 两步导入：
        // 1. 并发 IO 准备（file copy + size + hash, background）。
        // 2. 串行 MainActor insert + save（保留单 file save 粒度）。

        // 并发 IO 准备 (background)
        //   每张图产出: (url, destURL, fileSize, width, height, fileHash) 跟 (optional error)
        struct PreparedImport: Sendable {
            let url: URL
            let destURL: URL
            let fileSize: Int64
            let width: Int
            let height: Int
            let fileHash: String?
        }
        let supportedExts = supportedExtensions  // capture for detached closure
        // 分批 addTask + 每批 drain，限制并发并保留 allFiles 顺序。
        let batchSize = 8
        // 返回 (index, prep, url, error)，index 保留 allFiles 顺序。
        var prepared: [(Int, PreparedImport?, URL, Error?)] = []
        // stride 模式: 0, 8, 16, ... 每批 8 张，drain 完才进下一批。
        for batchStart in stride(from: 0, to: allFiles.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, allFiles.count)
            let batchResults: [(Int, PreparedImport?, URL, Error?)] = await withTaskGroup(of: (Int, PreparedImport?, URL, Error?).self) { group in
                for index in batchStart..<batchEnd {
                    let url = allFiles[index]
                    // index 是 allFiles 全局 index。
                    group.addTask {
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
                        if let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
                           let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] {
                            width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
                            height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
                        } else {
                            // CGImageSource 失败或 properties 解析失败, width/height 留 0
                            backgroundImporterLogger.error("ImageImporter.importURLs: CGImageSource 解析失败 (width/height=0), url=\(url.lastPathComponent, privacy: .public) dest=\(destURL.path, privacy: .public)")
                        }
                        // 1d) hash 计算 (background, IO 密集)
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
        // 按 index 排序，恢复 allFiles 顺序。
        prepared.sort { $0.0 < $1.0 }

        // 串行 MainActor insert + save。
        var inserted = 0
        var importedURLs: [URL] = []
        var skippedURLs: [URL] = []
        var failures: [(url: URL, error: Error)] = []
        for (index, prep, url, phase1Error) in prepared {
            if let error = phase1Error {
                // IO 准备失败 (file copy 失败)
                Logger.importer.error("复制失败: \(url.lastPathComponent, privacy: .public) - \(error.localizedDescription, privacy: .public)")
                failures.append((url, error))
            } else if let prep = prep {
                // IO 准备成功，插入 photo 并保存。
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
            // else: 不支持格式 = 跳过，不算 inserted 不算 failure。
            onProgress?(index + 1, total, inserted, failures.count, url)
        }

        // 记录到最近导入，供 File > Open Recent 菜单显示。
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


// TaskGroup closure 内使用的 nonisolated logger。
fileprivate nonisolated let backgroundImporterLogger = Logger(subsystem: Log.subsystem, category: "importer")
