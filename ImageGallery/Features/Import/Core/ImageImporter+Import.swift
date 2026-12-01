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
            Logger.importer.debug("  - \(url.path, privacy: .private)")
        }

        // 1. 先收集所有要导入的文件（递归文件夹）
        var allFiles: [URL] = []
        for url in urls {
            collectFiles(at: url, into: &allFiles)
        }

        guard !Task.isCancelled else {
            return ImportResult(inserted: 0, failures: [], cancelledURLs: allFiles)
        }

        Logger.importer.debug("展开后共 \(allFiles.count, privacy: .public) 个文件")

        // 1a. 识别同名 RAW+JPEG 配对。配对 RAW 作为主 JPEG 的存档，不独立建 Photo。
        let (rawPairs, pairedRAWURLs) = Self.detectRawJPEGPairs(in: allFiles)
        let rawByJPEG: [URL: URL] = Dictionary(uniqueKeysWithValues: rawPairs.map { ($0.jpegURL, $0.rawURL) })
        let primaryFiles = allFiles.filter { !pairedRAWURLs.contains($0) }
        if !rawPairs.isEmpty {
            Logger.importer.debug("检测到 \(rawPairs.count, privacy: .public) 组 RAW+JPEG 配对")
        }

        let total = primaryFiles.count
        onProgress?(0, total, 0, 0, primaryFiles.first)

        let journal: ImportOperationJournal
        do {
            journal = try ImportOperationJournal(storage: storage)
        } catch {
            Logger.importer.error("无法创建导入恢复日志: \(error.localizedDescription, privacy: .private)")
            return ImportResult(
                inserted: 0,
                failures: allFiles.map { ($0, error) }
            )
        }

        // 两步导入：
        // 1. 并发 IO 准备（file copy + size + hash, background）。
        // 2. 串行 MainActor insert + save（保留单 file save 粒度）。

        // 并发 IO 准备 (background)
        //   每张图产出: (url, destURL, fileSize, width, height, fileHash) 跟 (optional error)
        struct PreparedImport: Sendable {
            let url: URL
            /// Display name with the extension implied by the decoded bytes.
            let filename: String
            let destURL: URL
            let fileSize: Int64
            let width: Int
            let height: Int
            let fileHash: String?
            let fileCreatedAt: Date?
            let exif: PhotoEXIF
            /// 配对 RAW 在 Photos/ 里的存档路径（nil = 无配对）。
            let rawDestURL: URL?

            /// 本导入单元在 Photos/ 占用的所有文件（主文件 + 可选配对 RAW）。
            /// 用于取消/失败时的统一补偿删除。
            var allManagedFileURLs: [URL] {
                var urls = [destURL]
                if let rawDestURL { urls.append(rawDestURL) }
                return urls
            }
        }
        let supportedExts = supportedExtensions  // capture for detached closure
        let shouldReadEXIF = readsEXIF
        // 分批 addTask + 每批 drain，限制并发并保留 allFiles 顺序。
        let batchSize = 8
        // 返回 (index, prep, url, error)，index 保留 allFiles 顺序。
        var prepared: [(Int, PreparedImport?, URL, Error?)] = []
        // stride 模式: 0, 8, 16, ... 每批 8 张，drain 完才进下一批。
        for batchStart in stride(from: 0, to: primaryFiles.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, primaryFiles.count)
            let batchResults: [(Int, PreparedImport?, URL, Error?)] = await withTaskGroup(of: (Int, PreparedImport?, URL, Error?).self) { group in
                for index in batchStart..<batchEnd {
                    let url = primaryFiles[index]
                    // index 是 allFiles 全局 index。
                    group.addTask {
                        guard !Task.isCancelled else {
                            return (index, nil, url, CancellationError())
                        }
                        //   1a) 扩展名检查 (同步, 快)
                        guard supportedExts.contains(url.pathExtension.lowercased()) else {
                            return (index, nil, url, nil)  // 不支持格式 = 跳过
                        }
                        let width: Int
                        let height: Int
                        let isImage = Self.supportedImageExtensions.contains(url.pathExtension.lowercased())
                        var canonicalExtension: String?
                        var filename = url.lastPathComponent
                        do {
                            if isImage {
                                let validation = try ImageContentValidator.validate(at: url, supportedExtensions: Self.supportedImageExtensions)
                                width = validation.width
                                height = validation.height
                                canonicalExtension = validation.preferredExtension
                                if let canonicalExtension {
                                    filename = url.deletingPathExtension().lastPathComponent + "." + canonicalExtension
                                }
                            } else {
                                _ = try await MediaFileValidator.validate(at: url)
                                // Existing grid records retain their image dimension fields;
                                // zero denotes dimensions not applicable to this media.
                                width = 0
                                height = 0
                            }
                        } catch {
                            return (index, nil, url, error)
                        }
                        let fileCreatedAt = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
                        // 1b) file copy (background, IO 密集) — PhotoStorage.shared (单例, thread-safe)
                        let destURL: URL
                        do {
                            destURL = try storage.makeImportDestination(for: url, filenameExtension: canonicalExtension)
                            try await journal.recordPlannedDestination(destURL)
                            try storage.copyImportFile(from: url, to: destURL)
                        } catch {
                            return (index, nil, url, error)
                        }
                        // 1b') 配对 RAW 存档复制。RAW 复制失败不阻断主 JPEG，配对降级为纯 JPEG。
                        var rawDestURL: URL? = nil
                        if let rawSource = rawByJPEG[url] {
                            do {
                                let rawDest = try storage.makeImportDestination(for: rawSource)
                                try await journal.recordPlannedDestination(rawDest)
                                try storage.copyImportFile(from: rawSource, to: rawDest)
                                rawDestURL = rawDest
                            } catch {
                                backgroundImporterLogger.error("ImageImporter.importURLs: 配对 RAW 复制失败, 降级为纯 JPEG url=\(rawSource.lastPathComponent, privacy: .private) error=\(error.localizedDescription, privacy: .private)")
                            }
                        }
                        guard !Task.isCancelled else {
                            try? storage.delete(photoURL: destURL)
                            if let rawDestURL { try? storage.delete(photoURL: rawDestURL) }
                            return (index, nil, url, CancellationError())
                        }
                        // 1c) read size (同步, ImageIO)
                        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64) ?? 0
                        var exif = PhotoEXIF()
                        if isImage, let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
                           let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] {
                            if shouldReadEXIF {
                                exif = PhotoEXIFReader.parse(properties)
                            }
                        } else if isImage {
                            // The source was already validated before copy.
                            // Keep the import valid if a second metadata-only
                            // decode fails, while retaining its dimensions.
                            backgroundImporterLogger.error("ImageImporter.importURLs: 已验证图片的元数据解析失败, url=\(url.lastPathComponent, privacy: .private) dest=\(destURL.path, privacy: .private)")
                        }
                        // 1d) hash 计算 (background, IO 密集)
                        let fileHash = await Self.computeFileHashAsync(at: destURL)
                        guard !Task.isCancelled else {
                            try? storage.delete(photoURL: destURL)
                            if let rawDestURL { try? storage.delete(photoURL: rawDestURL) }
                            return (index, nil, url, CancellationError())
                        }
                        return (
                            index,
                            PreparedImport(
                                url: url,
                                filename: filename,
                                destURL: destURL,
                                fileSize: fileSize,
                                width: width,
                                height: height,
                                fileHash: fileHash,
                                fileCreatedAt: fileCreatedAt,
                                exif: exif,
                                rawDestURL: rawDestURL
                            ),
                            url,
                            nil
                        )
                    }
                }
                var results: [(Int, PreparedImport?, URL, Error?)] = []
                for await result in group {
                    results.append(result)
                }
                return results
            }
            prepared.append(contentsOf: batchResults)
            if Task.isCancelled { break }
        }
        // 按 index 排序，恢复 allFiles 顺序。
        prepared.sort { $0.0 < $1.0 }

        // A cancellation may arrive while a batch is being drained. In that
        // case later batches were never scheduled, so report every source as
        // cancelled rather than accidentally presenting unscheduled files as
        // unsupported/skipped. Any successful copy from the active batch is
        // compensation work and must not outlive the cancelled operation.
        if Task.isCancelled {
            for (_, prep, _, _) in prepared {
                if let prep {
                    for fileURL in prep.allManagedFileURLs {
                        do { try storage.delete(photoURL: fileURL) }
                        catch {
                            Logger.importer.error("取消导入时的文件补偿失败: \(error.localizedDescription, privacy: .private)")
                        }
                    }
                }
            }
            // Keep the journal after cancellation. If a deletion above failed,
            // startup recovery still has the planned destination to retry.
            return ImportResult(
                inserted: 0,
                failures: [],
                cancelledURLs: allFiles
            )
        }

        // 串行 MainActor insert + save。
        var inserted = 0
        var importedURLs: [URL] = []
        var recentPhotoURLs: [URL] = []
        var skippedURLs: [URL] = []
        var failures: [(url: URL, error: Error)] = []
        var requiresStartupRecovery = false
        for preparedIndex in prepared.indices {
            if Task.isCancelled {
                let cancelled = prepared[preparedIndex...]
                for (_, prep, _, _) in cancelled {
                    if let prep {
                        for fileURL in prep.allManagedFileURLs {
                            do { try storage.delete(photoURL: fileURL) }
                            catch {
                                Logger.importer.error("取消导入时的文件补偿失败: \(error.localizedDescription, privacy: .private)")
                            }
                        }
                    }
                }
                // Retain the journal for conservative startup recovery.
                RecentPhotosStore.shared.recordImports(recentPhotoURLs)
                return ImportResult(
                    inserted: inserted,
                    failures: failures,
                    importedURLs: importedURLs,
                    skippedURLs: skippedURLs,
                    cancelledURLs: cancelled.map(\.2)
                )
            }

            let (index, prep, url, phase1Error) = prepared[preparedIndex]
            if let error = phase1Error {
                if error is CancellationError {
                    let cancelled = prepared[preparedIndex...]
                    for (_, futurePrep, _, _) in cancelled {
                        if let futurePrep {
                            for fileURL in futurePrep.allManagedFileURLs {
                                do { try storage.delete(photoURL: fileURL) }
                                catch {
                                    Logger.importer.error("取消导入时的文件补偿失败: \(error.localizedDescription, privacy: .private)")
                                }
                            }
                        }
                    }
                    // Retain the journal for conservative startup recovery.
                    RecentPhotosStore.shared.recordImports(recentPhotoURLs)
                    return ImportResult(
                        inserted: inserted,
                        failures: failures,
                        importedURLs: importedURLs,
                        skippedURLs: skippedURLs,
                        cancelledURLs: cancelled.map(\.2)
                    )
                }
                // IO 准备失败 (file copy 失败)
                Logger.importer.error("复制失败: \(url.lastPathComponent, privacy: .private) - \(error.localizedDescription, privacy: .private)")
                failures.append((url, error))
            } else if let prep = prep {
                // IO 准备成功，插入 photo 并保存。
                let photo = Photo(
                    filename: webSources[url]?.importedFilename(downloadedURL: url) ?? prep.filename,
                    fileURL: prep.destURL,
                    fileSize: prep.fileSize,
                    width: prep.width,
                    height: prep.height
                )
                photo.folder = folder
                photo.fileHash = prep.fileHash
                photo.rawFileURL = prep.rawDestURL
                photo.sourcePageURL = webSources[url]?.sourcePageURL
                photo.sourceImageURL = webSources[url]?.imageURL
                let metadataDraft = PhotoMetadataResolver.resolve(
                    exif: prep.exif,
                    fileCreatedAt: prep.fileCreatedAt,
                    importedAt: photo.importedAt,
                    preferredSource: preferredTimeSource,
                    readsEXIF: readsEXIF
                )
                let metadata = PhotoMetadata(
                    photoID: photo.id,
                    capturedAt: metadataDraft.capturedAt,
                    captureDateSource: metadataDraft.captureDateSource,
                    fileCreatedAt: metadataDraft.fileCreatedAt,
                    originalTimeZoneOffsetMinutes: metadataDraft.originalTimeZoneOffsetMinutes,
                    originalDateTimeText: metadataDraft.originalDateTimeText,
                    camera: metadataDraft.camera,
                    lens: metadataDraft.lens,
                    focalLengthMM: metadataDraft.focalLengthMM,
                    apertureFNumber: metadataDraft.apertureFNumber,
                    exposureSeconds: metadataDraft.exposureSeconds,
                    iso: metadataDraft.iso
                )
                modelContext.insert(photo)
                modelContext.insert(metadata)
                let albumMembership = folder.map {
                    PhotoAlbumMembership(photoID: photo.id, albumID: $0.id)
                }
                if let albumMembership {
                    modelContext.insert(albumMembership)
                }
                do {
                    try modelContext.save()
                    Logger.importer.info("已导入: \(url.lastPathComponent, privacy: .private)")
                    inserted += 1
                    // ImportResult keeps source URLs for report correlation;
                    // Open Recent must persist the managed library URL.
                    importedURLs.append(url)
                    recentPhotoURLs.append(prep.destURL)
                } catch {
                    Logger.importer.error("保存失败: \(error.localizedDescription, privacy: .private)")
                    // The file is not part of the library until metadata is
                    // saved. Delete the copy and mark the inserted model as
                    // deleted so a later unrelated save cannot resurrect it.
                    modelContext.delete(photo)
                    modelContext.delete(metadata)
                    if let albumMembership {
                        modelContext.delete(albumMembership)
                    }
                    for fileURL in prep.allManagedFileURLs {
                        do {
                            try storage.delete(photoURL: fileURL)
                        } catch {
                            requiresStartupRecovery = true
                            Logger.importer.error("保存失败后的文件补偿失败: \(error.localizedDescription, privacy: .private)")
                        }
                    }
                    failures.append((url, error))
                }
            } else {
                skippedURLs.append(url)
            }
            // else: 不支持格式 = 跳过，不算 inserted 不算 failure。
            onProgress?(index + 1, total, inserted, failures.count, url)
        }

        // 记录到最近导入，供 File > Open Recent 菜单显示。
        RecentPhotosStore.shared.recordImports(recentPhotoURLs)
        if !recentPhotoURLs.isEmpty {
            let thumbnailURLs = recentPhotoURLs.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            let documentURLs = recentPhotoURLs.filter { LibraryMediaKind.candidate(for: $0) == .document }
            Task.detached(priority: .utility) {
                await ImageLoader.generateImportedThumbnailRenditions(urls: thumbnailURLs)
            }
            if !documentURLs.isEmpty {
                Task.detached(priority: .utility) {
                    await DocumentThumbnailGenerator.prefetch(urls: documentURLs)
                }
            }
        }

        // Every planned destination is now either represented by SwiftData or
        // has been compensated. If removal itself fails, startup recovery can
        // safely re-check the same entries against the database.
        if !requiresStartupRecovery {
            try? await journal.complete()
        }

        return ImportResult(
            inserted: inserted,
            failures: failures,
            importedURLs: importedURLs,
            skippedURLs: skippedURLs,
            cancelledURLs: []
        )
    }
}


// TaskGroup closure 内使用的 nonisolated logger。
fileprivate nonisolated let backgroundImporterLogger = Logger(subsystem: Log.subsystem, category: "importer")
