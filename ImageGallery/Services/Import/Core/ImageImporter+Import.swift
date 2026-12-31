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
    private struct ImportInsertionState {
        var inserted = 0
        var importedURLs: [URL] = []
        var recentPhotoURLs: [URL] = []
        var skippedURLs: [URL] = []
        var failures: [(url: URL, error: Error)] = []
        var requiresStartupRecovery = false
    }

    private struct PendingImport {
        let photo: Photo
        let metadata: PhotoMetadata
        let membership: PhotoAlbumMembership?
    }

    /// 导入一组 URL，自动处理文件和文件夹
    /// 返回 ImportResult。SwiftData save 仍在主线程，hash 计算不阻塞 UI。
    @discardableResult
    func importURLs(_ urls: [URL]) async -> ImportResult {
        Logger.importer.debug("importURLs 收到 \(urls.count, privacy: .public) 个 URL")
        for url in urls {
            Logger.importer.debug("  - \(url.path, privacy: .private)")
        }

        // 1. 先收集所有要导入的文件（递归文件夹）
        let allFiles = collectImportFiles(urls)
        guard !Task.isCancelled else {
            return ImportResult(inserted: 0, failures: [], cancelledURLs: allFiles)
        }

        Logger.importer.debug("展开后共 \(allFiles.count, privacy: .public) 个文件")

        // 1a. 识别同名 RAW+JPEG 配对。配对 RAW 作为主 JPEG 的存档，不独立建 Photo。
        let (primaryFiles, rawByJPEG) = Self.pairRAWJPEGSources(in: allFiles)
        let total = primaryFiles.count
        onProgress?(0, total, 0, 0, primaryFiles.first)

        let journal: ImportOperationJournal
        switch makeImportJournal() {
        case let .success(created):
            journal = created
        case let .failure(error):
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
        let prepared = await prepareImports(primaryFiles: primaryFiles, rawByJPEG: rawByJPEG, journal: journal)

        // A cancellation may arrive while a batch is being drained. In that
        // case later batches were never scheduled, so report every source as
        // cancelled rather than accidentally presenting unscheduled files as
        // unsupported/skipped. Any successful copy from the active batch is
        // compensation work and must not outlive the cancelled operation.
        if Task.isCancelled {
            compensateManagedFiles(prepared)
            // Keep the journal after cancellation. If a deletion above failed,
            // startup recovery still has the planned destination to retry.
            return ImportResult(
                inserted: 0,
                failures: [],
                cancelledURLs: allFiles
            )
        }

        // 串行 MainActor insert + save。
        return await insertPreparedImports(prepared, total: total, journal: journal)
    }

    private func collectImportFiles(_ urls: [URL]) -> [URL] {
        var allFiles: [URL] = []
        for url in urls {
            collectFiles(at: url, into: &allFiles)
        }
        return allFiles
    }

    private static func pairRAWJPEGSources(
        in allFiles: [URL]
    ) -> (primaryFiles: [URL], rawByJPEG: [URL: URL]) {
        let (rawPairs, pairedRAWURLs) = detectRawJPEGPairs(in: allFiles)
        let rawByJPEG: [URL: URL] = Dictionary(uniqueKeysWithValues: rawPairs.map { ($0.jpegURL, $0.rawURL) })
        let primaryFiles = allFiles.filter { !pairedRAWURLs.contains($0) }
        if !rawPairs.isEmpty {
            Logger.importer.debug("检测到 \(rawPairs.count, privacy: .public) 组 RAW+JPEG 配对")
        }
        return (primaryFiles, rawByJPEG)
    }

    private func makeImportJournal() -> Result<ImportOperationJournal, Error> {
        do {
            return .success(try ImportOperationJournal(storage: storage))
        } catch {
            Logger.importer.error("无法创建导入恢复日志: \(error.localizedDescription, privacy: .private)")
            return .failure(error)
        }
    }

    /// 串行执行 MainActor 插入、保存、进度回调和收尾。
    private func insertPreparedImports(
        _ prepared: [(Int, PreparedImport?, URL, Error?)],
        total: Int,
        journal: ImportOperationJournal
    ) async -> ImportResult {
        var state = ImportInsertionState()
        for preparedIndex in prepared.indices {
            if Task.isCancelled {
                return cancelledImportsResult(prepared: prepared, from: preparedIndex, state: state)
            }
            if let result = insertPreparedUnit(prepared: prepared, at: preparedIndex, total: total, state: &state) {
                return result
            }
        }

        recordImportedPhotos(state.recentPhotoURLs)
        // Every planned destination is now either represented by SwiftData or
        // has been compensated. If removal itself fails, startup recovery can
        // safely re-check the same entries against the database.
        if !state.requiresStartupRecovery {
            try? await journal.complete()
        }

        return ImportResult(
            inserted: state.inserted,
            failures: state.failures,
            importedURLs: state.importedURLs,
            skippedURLs: state.skippedURLs,
            cancelledURLs: []
        )
    }

    /// Processes one prepared unit. Returns an early result only when a
    /// cancellation error ends the loop.
    private func insertPreparedUnit(
        prepared: [(Int, PreparedImport?, URL, Error?)],
        at preparedIndex: Int,
        total: Int,
        state: inout ImportInsertionState
    ) -> ImportResult? {
        let (index, prep, url, phase1Error) = prepared[preparedIndex]
        if let error = phase1Error {
            if error is CancellationError {
                return cancelledImportsResult(prepared: prepared, from: preparedIndex, state: state)
            }
            // IO 准备失败 (file copy 失败)
            Logger.importer.error("复制失败: \(url.lastPathComponent, privacy: .private) - \(error.localizedDescription, privacy: .private)")
            state.failures.append((url, error))
        } else if let prep {
            // IO 准备成功，插入 photo 并保存。
            let pending = makePendingImport(for: prep, url: url)
            persistPendingImport(pending, prep: prep, url: url, state: &state)
        } else {
            state.skippedURLs.append(url)
        }
        // else: 不支持格式 = 跳过，不算 inserted 不算 failure。
        onProgress?(index + 1, total, state.inserted, state.failures.count, url)
        return nil
    }

    private func cancelledImportsResult(
        prepared: [(Int, PreparedImport?, URL, Error?)],
        from index: Int,
        state: ImportInsertionState
    ) -> ImportResult {
        let cancelled = prepared[index...]
        compensateManagedFiles(Array(cancelled))
        // Retain the journal for conservative startup recovery.
        RecentPhotosStore.shared.recordImports(state.recentPhotoURLs)
        return ImportResult(
            inserted: state.inserted,
            failures: state.failures,
            importedURLs: state.importedURLs,
            skippedURLs: state.skippedURLs,
            cancelledURLs: cancelled.map(\.2)
        )
    }

    private func makePendingImport(for prep: PreparedImport, url: URL) -> PendingImport {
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
        let albumMembership = folder.map {
            PhotoAlbumMembership(photoID: photo.id, albumID: $0.id)
        }
        return PendingImport(photo: photo, metadata: metadata, membership: albumMembership)
    }

    private func persistPendingImport(
        _ pending: PendingImport,
        prep: PreparedImport,
        url: URL,
        state: inout ImportInsertionState
    ) {
        modelContext.insert(pending.photo)
        modelContext.insert(pending.metadata)
        if let membership = pending.membership {
            modelContext.insert(membership)
        }
        do {
            try modelContext.save()
            Logger.importer.info("已导入: \(url.lastPathComponent, privacy: .private)")
            state.inserted += 1
            // ImportResult keeps source URLs for report correlation;
            // Open Recent must persist the managed library URL.
            state.importedURLs.append(url)
            state.recentPhotoURLs.append(prep.destURL)
        } catch {
            Logger.importer.error("保存失败: \(error.localizedDescription, privacy: .private)")
            rollbackPendingImport(pending, prep: prep, url: url, saveError: error, state: &state)
        }
    }

    private func rollbackPendingImport(
        _ pending: PendingImport,
        prep: PreparedImport,
        url: URL,
        saveError: Error,
        state: inout ImportInsertionState
    ) {
        // The file is not part of the library until metadata is
        // saved. Delete the copy and mark the inserted model as
        // deleted so a later unrelated save cannot resurrect it.
        modelContext.delete(pending.photo)
        modelContext.delete(pending.metadata)
        if let membership = pending.membership {
            modelContext.delete(membership)
        }
        for fileURL in prep.allManagedFileURLs {
            do {
                try storage.delete(photoURL: fileURL)
            } catch {
                state.requiresStartupRecovery = true
                Logger.importer.error("保存失败后的文件补偿失败: \(error.localizedDescription, privacy: .private)")
            }
        }
        state.failures.append((url, saveError))
    }

    // 记录到最近导入，供 File > Open Recent 菜单显示。
    private func recordImportedPhotos(_ recentPhotoURLs: [URL]) {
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
    }

    /// Deletes files already copied for prepared units that will not be saved.
    private func compensateManagedFiles(_ prepared: [(Int, PreparedImport?, URL, Error?)]) {
        for (_, prep, _, _) in prepared {
            if let prep { compensateManagedFiles(prep) }
        }
    }

    private func compensateManagedFiles(_ prep: PreparedImport) {
        for fileURL in prep.allManagedFileURLs {
            do { try storage.delete(photoURL: fileURL) }
            catch {
                Logger.importer.error("取消导入时的文件补偿失败: \(error.localizedDescription, privacy: .private)")
            }
        }
    }
}
