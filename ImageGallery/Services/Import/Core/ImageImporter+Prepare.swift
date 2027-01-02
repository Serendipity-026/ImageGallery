//
//  ImageImporter+Prepare.swift
//  ImageGallery
//
//  Background IO preparation for the import pipeline. Each unit is validated,
//  copied, read for metadata and hashed; MainActor insertion lives in
//  ImageImporter+Import.swift.
//

import CryptoKit
import Foundation
import ImageIO
import SwiftData
import os

extension ImageImporter {
    private struct PrepareEnvironment: Sendable {
        let supportedExtensions: Set<String>
        let readsEXIF: Bool
        let storage: PhotoStorage
        let journal: ImportOperationJournal
    }

    private struct ValidatedSource {
        let width: Int
        let height: Int
        let canonicalExtension: String?
        let filename: String
    }

    /// Background IO preparation: validate, copy, read metadata and hash each
    /// primary file in bounded batches, returning results in source order.
    func prepareImports(
        primaryFiles: [URL],
        rawByJPEG: [URL: URL],
        journal: ImportOperationJournal
    ) async -> [(Int, PreparedImport?, URL, Error?)] {
        let environment = PrepareEnvironment(
            supportedExtensions: supportedExtensions,
            readsEXIF: readsEXIF,
            storage: storage,
            journal: journal
        )
        var prepared: [(Int, PreparedImport?, URL, Error?)] = []
        // Adds tasks in batches and drains each batch to bound concurrency while preserving allFiles order.
        let batchSize = 8
        // Stride pattern: 0, 8, 16, ... — 8 images per batch, drained before the next batch starts.
        for batchStart in stride(from: 0, to: primaryFiles.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, primaryFiles.count)
            let batchResults = await Self.prepareBatch(
                primaryFiles: primaryFiles,
                range: batchStart..<batchEnd,
                rawByJPEG: rawByJPEG,
                environment: environment
            )
            prepared.append(contentsOf: batchResults)
            if Task.isCancelled { break }
        }
        // Sort by index to restore allFiles order.
        prepared.sort { $0.0 < $1.0 }
        return prepared
    }

    /// Runs one bounded batch of preparation tasks and drains them before the
    /// caller starts the next batch.
    private static func prepareBatch(
        primaryFiles: [URL],
        range: Range<Int>,
        rawByJPEG: [URL: URL],
        environment: PrepareEnvironment
    ) async -> [(Int, PreparedImport?, URL, Error?)] {
        await withTaskGroup(of: (Int, PreparedImport?, URL, Error?).self) { group in
            for index in range {
                let url = primaryFiles[index]
                let rawSource = rawByJPEG[url]
                // index is the global index within allFiles.
                group.addTask {
                    await Self.prepareUnit(index: index, url: url, rawSource: rawSource, environment: environment)
                }
            }
            var results: [(Int, PreparedImport?, URL, Error?)] = []
            for await result in group {
                results.append(result)
            }
            return results
        }
    }

    /// Validates, copies, reads metadata and hashes one primary file. Any
    /// copied files are removed when cancellation arrives before completion.
    private static func prepareUnit(
        index: Int, url: URL, rawSource: URL?, environment: PrepareEnvironment
    ) async -> (Int, PreparedImport?, URL, Error?) {
        guard !Task.isCancelled else {
            return (index, nil, url, CancellationError())
        }
        //   1a) Extension check (synchronous, fast)
        guard environment.supportedExtensions.contains(url.pathExtension.lowercased()) else {
            return (index, nil, url, nil)  // Unsupported format → skip
        }
        let isImage = Self.supportedImageExtensions.contains(url.pathExtension.lowercased())
        let validated: ValidatedSource
        do {
            validated = try await validateSource(url: url, isImage: isImage)
        } catch {
            return (index, nil, url, error)
        }
        let fileCreatedAt = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
        // 1b) File copy (background, IO-heavy) — PhotoStorage.shared (singleton, thread-safe)
        let destURL: URL
        do {
            destURL = try await copyPrimaryFile(
                url: url, canonicalExtension: validated.canonicalExtension, environment: environment)
        } catch {
            return (index, nil, url, error)
        }
        // 1b') Paired RAW archive copy. A RAW copy failure does not block the primary JPEG;
        // the pair degrades to JPEG only.
        var rawDestURL: URL? = nil
        if let rawSource {
            rawDestURL = await copyPairedRAW(rawSource: rawSource, environment: environment)
        }
        guard !Task.isCancelled else {
            return cancelledPreparation(index: index, url: url, copied: (destURL, rawDestURL), environment: environment)
        }
        // 1c) Read size (synchronous, ImageIO)
        let metadata = readFileMetadata(destURL: destURL, url: url, isImage: isImage, readsEXIF: environment.readsEXIF)
        // 1d) Hash computation (background, IO-heavy)
        let fileHash = await Self.computeFileHashAsync(at: destURL)
        guard !Task.isCancelled else {
            return cancelledPreparation(index: index, url: url, copied: (destURL, rawDestURL), environment: environment)
        }
        return (
            index,
            PreparedImport(
                url: url,
                filename: validated.filename,
                destURL: destURL,
                fileSize: metadata.size,
                width: validated.width,
                height: validated.height,
                fileHash: fileHash,
                fileCreatedAt: fileCreatedAt,
                exif: metadata.exif,
                rawDestURL: rawDestURL
            ),
            url,
            nil
        )
    }

    private static func validateSource(url: URL, isImage: Bool) async throws -> ValidatedSource {
        var canonicalExtension: String?
        var filename = url.lastPathComponent
        let width: Int
        let height: Int
        if isImage {
            let validation = try ImageContentValidator.validate(
                at: url, supportedExtensions: Self.supportedImageExtensions)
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
        return ValidatedSource(width: width, height: height, canonicalExtension: canonicalExtension, filename: filename)
    }

    private static func copyPrimaryFile(
        url: URL,
        canonicalExtension: String?,
        environment: PrepareEnvironment
    ) async throws -> URL {
        let destURL = try environment.storage.makeImportDestination(for: url, filenameExtension: canonicalExtension)
        try await environment.journal.recordPlannedDestination(destURL)
        try environment.storage.copyImportFile(from: url, to: destURL)
        return destURL
    }

    /// Copies the paired RAW archive when present. A RAW copy failure does not
    /// block the primary JPEG; the pair degrades to JPEG only.
    private static func copyPairedRAW(rawSource: URL, environment: PrepareEnvironment) async -> URL? {
        do {
            let rawDest = try environment.storage.makeImportDestination(for: rawSource)
            try await environment.journal.recordPlannedDestination(rawDest)
            try environment.storage.copyImportFile(from: rawSource, to: rawDest)
            return rawDest
        } catch {
            backgroundImporterLogger.error(
                "ImageImporter.importURLs: paired RAW copy failed, degrading to JPEG only url=\(rawSource.lastPathComponent, privacy: .private) error=\(error.localizedDescription, privacy: .private)"
            )
            return nil
        }
    }

    private static func cancelledPreparation(
        index: Int,
        url: URL,
        copied: (URL, URL?),
        environment: PrepareEnvironment
    ) -> (Int, PreparedImport?, URL, Error?) {
        try? environment.storage.delete(photoURL: copied.0)
        if let rawDest = copied.1 { try? environment.storage.delete(photoURL: rawDest) }
        return (index, nil, url, CancellationError())
    }

    private static func readFileMetadata(
        destURL: URL,
        url: URL,
        isImage: Bool,
        readsEXIF: Bool
    ) -> (size: Int64, exif: PhotoEXIF) {
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64) ?? 0
        var exif = PhotoEXIF()
        if isImage, let imageSource = CGImageSourceCreateWithURL(destURL as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any]
        {
            if readsEXIF {
                exif = PhotoEXIFReader.parse(properties)
            }
        } else if isImage {
            // The source was already validated before copy.
            // Keep the import valid if a second metadata-only
            // decode fails, while retaining its dimensions.
            backgroundImporterLogger.error(
                "ImageImporter.importURLs: metadata parse failed for validated image, url=\(url.lastPathComponent, privacy: .private) dest=\(destURL.path, privacy: .private)"
            )
        }
        return (fileSize, exif)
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
    /// Archive path of the paired RAW inside Photos/ (nil = no pair).
    let rawDestURL: URL?

    /// All files this import unit occupies inside Photos/ (primary file + optional paired RAW).
    /// Used for unified compensation deletion on cancel or failure.
    var allManagedFileURLs: [URL] {
        var urls = [destURL]
        if let rawDestURL { urls.append(rawDestURL) }
        return urls
    }
}

// Nonisolated logger used inside TaskGroup closures.
nonisolated let backgroundImporterLogger = Logger(subsystem: Log.subsystem, category: "importer")
