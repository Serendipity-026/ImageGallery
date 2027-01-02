//
//  ImageImporter+Import.swift
//  ImageGallery
//
//  ImageImporter import pipeline.
//  Imports run as background IO preparation followed by MainActor SwiftData
//  insert/save work so hashing and file reads do not block the UI.
//
//  Related symbols:
//    - ImageImporter (main file) — importURLs is an ImageImporter member method
//    - ImportProgress — onProgress parameters match (current, total, inserted, failureCount)
//    - ImportResult — return value
//    - DuplicateCheckResult — returned by findDuplicates
//    - collectFiles — recursive folder expansion
//    - PhotoStorage (storage stored property) — used by importSingleImage
//    - ModelContext (modelContext stored property) — save
//    - Photo @Model (SwiftData) — insert
//    - ContentView / ContentViewModel.startImport (main callers)
//

import CryptoKit
import Foundation
import ImageIO
import SwiftData
import os

// Logger.importer inside the @MainActor struct scope is inferred as main-actor
// isolated; TaskGroup closures use the file-level nonisolated logger.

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

    /// Imports a set of URLs, expanding files and folders automatically.
    /// Returns ImportResult. SwiftData saves stay on the main thread; hashing does not block the UI.
    @discardableResult
    func importURLs(_ urls: [URL]) async -> ImportResult {
        Logger.importer.debug("importURLs received \(urls.count, privacy: .public) URL(s)")
        for url in urls {
            Logger.importer.debug("  - \(url.path, privacy: .private)")
        }

        // 1. Collect every file to import first (expanding folders recursively).
        let allFiles = collectImportFiles(urls)
        guard !Task.isCancelled else {
            return ImportResult(inserted: 0, failures: [], cancelledURLs: allFiles)
        }

        Logger.importer.debug("Expanded to \(allFiles.count, privacy: .public) files")

        // 1a. Detect same-name RAW+JPEG pairs. The paired RAW is archived for the
        // primary JPEG and does not become its own Photo.
        let (primaryFiles, rawByJPEG) = Self.pairRAWJPEGSources(in: allFiles)
        let total = primaryFiles.count
        onProgress?(0, total, 0, 0, primaryFiles.first)

        let journal: ImportOperationJournal
        switch makeImportJournal() {
        case .success(let created):
            journal = created
        case .failure(let error):
            return ImportResult(
                inserted: 0,
                failures: allFiles.map { ($0, error) }
            )
        }

        // Two-phase import:
        // 1. Concurrent IO preparation (file copy + size + hash, background).
        // 2. Serial MainActor insert + save (keeps per-file save granularity).

        // Concurrent IO preparation (background).
        //   Each image yields (url, destURL, fileSize, width, height, fileHash) plus an optional error.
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

        // Serial MainActor insert + save.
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
            Logger.importer.debug("Detected \(rawPairs.count, privacy: .public) RAW+JPEG pair(s)")
        }
        return (primaryFiles, rawByJPEG)
    }

    private func makeImportJournal() -> Result<ImportOperationJournal, Error> {
        do {
            return .success(try ImportOperationJournal(storage: storage))
        } catch {
            Logger.importer.error(
                "Failed to create import recovery journal: \(error.localizedDescription, privacy: .private)")
            return .failure(error)
        }
    }

    /// Runs the serial MainActor insertion, saving, progress callbacks, and cleanup.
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
            // IO preparation failed (file copy error).
            Logger.importer.error(
                "Copy failed: \(url.lastPathComponent, privacy: .private) - \(error.localizedDescription, privacy: .private)"
            )
            state.failures.append((url, error))
        } else if let prep {
            // IO preparation succeeded; insert the photo and save.
            let pending = makePendingImport(for: prep, url: url)
            persistPendingImport(pending, prep: prep, url: url, state: &state)
        } else {
            state.skippedURLs.append(url)
        }
        // Otherwise: unsupported format → skipped; counted as neither inserted nor failed.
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
            Logger.importer.info("Imported: \(url.lastPathComponent, privacy: .private)")
            state.inserted += 1
            // ImportResult keeps source URLs for report correlation;
            // Open Recent must persist the managed library URL.
            state.importedURLs.append(url)
            state.recentPhotoURLs.append(prep.destURL)
        } catch {
            Logger.importer.error("Save failed: \(error.localizedDescription, privacy: .private)")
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
                Logger.importer.error(
                    "File compensation failed after save failure: \(error.localizedDescription, privacy: .private)")
            }
        }
        state.failures.append((url, saveError))
    }

    // Record the import in recents so it appears under File > Open Recent.
    private func recordImportedPhotos(_ recentPhotoURLs: [URL]) {
        RecentPhotosStore.shared.recordImports(recentPhotoURLs)
        if !recentPhotoURLs.isEmpty {
            let thumbnailURLs = recentPhotoURLs.filter {
                Self.supportedImageExtensions.contains($0.pathExtension.lowercased())
            }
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
            do { try storage.delete(photoURL: fileURL) } catch {
                Logger.importer.error(
                    "File compensation failed while cancelling the import: \(error.localizedDescription, privacy: .private)"
                )
            }
        }
    }
}
