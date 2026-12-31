//
//  ImageImporter+Prepare.swift
//  ImageGallery
//
//  Background IO preparation for the import pipeline. Each unit is validated,
//  copied, read for metadata and hashed; MainActor insertion lives in
//  ImageImporter+Import.swift.
//

import Foundation
import ImageIO
import CryptoKit
import SwiftData
import os

extension ImageImporter {

    /// Background IO preparation: validate, copy, read metadata and hash each
    /// primary file in bounded batches, returning results in source order.
    func prepareImports(
        primaryFiles: [URL],
        rawByJPEG: [URL: URL],
        journal: ImportOperationJournal
    ) async -> [(Int, PreparedImport?, URL, Error?)] {
        let supportedExts = supportedExtensions
        let shouldReadEXIF = readsEXIF
        var prepared: [(Int, PreparedImport?, URL, Error?)] = []
        // 分批 addTask + 每批 drain，限制并发并保留 allFiles 顺序。
        let batchSize = 8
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
        return prepared
    }

}

/// One unit's background IO results before the MainActor insert phase.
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


// TaskGroup closure 内使用的 nonisolated logger。
nonisolated let backgroundImporterLogger = Logger(subsystem: Log.subsystem, category: "importer")
