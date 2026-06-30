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

// 导入进度信息
// V5.15: 加 inserted + failureCount 字段——UI 显示"X/Y · N 失败"更准确
//   inserted: 成功导入数（不含 unsupported format skip）
//   failureCount: 失败数（importSingleImage 返回 Error 的）
struct ImportProgress: Equatable {
    var current: Int = 0
    var total: Int = 0
    var inserted: Int = 0
    var failureCount: Int = 0
    var isImporting: Bool = false

    /// V6.95.51 (P3 修): fraction 是真源, ContentView 改用 .fraction 读 (不再外部重算)
    /// V6.95.51 (P3 清理): 删 displayText + percentText 0 reader (V6.37.10 状态条改 inline 渲染, 不再调 .displayText)
    ///   displayText 之前是 V6.37.10 加的 helper — 之后被 status bar 改 inline, 字段成 dead code
    ///   percentText 注释说"保留向后兼容"但 V5.15 后 0 reader, 真不需要保留
    var fraction: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
}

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

    /// V5.13: 注入 PhotoStorage 便于测试（默认 .shared 向后兼容）
    var storage: PhotoStorage = .shared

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
        //   Phase 2 串行 insert + save 保留 MainActor 隔离 (保持原 importSingleImage 行为)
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

        // Phase 2: 串行 MainActor insert + save (保持原 importSingleImage 行为)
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

    /// V5.13: 返回 Optional<Error>——nil = 成功（或不支持格式跳过），非 nil = 失败
    /// V6.95.0: 改 async — SHA256 计算卸到 background task, 不阻塞主线程
    /// V6.95.53 (V-8 P3): 保留作单 file import helper — V-8 P3 拆 importURLs 为 2 阶段 (Phase 1 并发 IO / Phase 2 串行 insert)
    ///   importURLs 不再调此方法 (走 TaskGroup 内 inline 逻辑)
    ///   保留函数体供未来 single-file reimport 场景复用 (e.g. user 拖拽单 file, 单独 retry 1 个失败 file)
    ///   不标 @available deprecated — 没 caller warning, 但有重启用价值, 保留为 utility
    private func importSingleImage(at url: URL) async -> Error? {
        guard supportedExtensions.contains(url.pathExtension.lowercased()) else {
            Logger.importer.debug("跳过不支持的格式: \(url.lastPathComponent, privacy: .public)")
            return nil  // 不支持格式 = 跳过而非失败
        }

        // V3.6: 用 PhotoStorage 服务复制文件（替代原硬编码路径）
        // V5.13: 用注入的 storage（默认 .shared）便于测试
        let destURL: URL
        do {
            destURL = try storage.importFile(from: url)
        } catch {
            Logger.importer.error("复制失败: \(url.lastPathComponent, privacy: .public) - \(error.localizedDescription, privacy: .public)")
            return error
        }

        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64) ?? 0
        var width = 0, height = 0

        if let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
           let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] {
            width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
            height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        }

        // V6.95.0: SHA256 hash 走 background task (之前在主线程 — 50MB RAW 卡 100ms-1s)
        let fileHash = await Self.computeFileHashAsync(at: destURL)

        let photo = Photo(
            filename: url.lastPathComponent,
            fileURL: destURL,
            fileSize: fileSize,
            width: width,
            height: height
        )
        photo.folder = folder
        photo.fileHash = fileHash
        modelContext.insert(photo)
        do {
            try modelContext.save()
            Logger.importer.info("已导入: \(url.lastPathComponent, privacy: .public)")
            return nil
        } catch {
            Logger.importer.error("保存失败: \(error.localizedDescription, privacy: .public)")
            return error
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

/// V5.13: 导入结果——inserted 数 + 失败列表
/// - inserted: 成功导入数（含跳过的不支持格式——不算失败）
/// - failures: (URL, Error) 对——调用方接 toast
struct ImportResult {
    let inserted: Int
    let failures: [(url: URL, error: Error)]

    var hasFailures: Bool { !failures.isEmpty }
    var failureCount: Int { failures.count }
}
