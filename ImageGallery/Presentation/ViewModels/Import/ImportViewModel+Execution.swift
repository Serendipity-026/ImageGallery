//
//  ImportViewModel+Execution.swift
//  ImageGallery
//

import Foundation
import os

extension ImportViewModel {
    /// Performs the actual async import and records the import report.
    func importPhotos(
        urls: [URL],
        operationID: UUID? = nil,
        knownSkippedURLs: [URL] = []
    ) async {
        let startedAt = importSessionStartedAt ?? Date()
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        guard let modelContext = dependencies.context.modelContext() else {
            finishImportForMissingContext(operationID: operationID)
            return
        }
        let importer = ImageImporter(
            modelContext: modelContext,
            folder: dependencies.context.currentFolder(),
            readsEXIF: settings.readEXIF,
            preferredTimeSource: DefaultTimeSource(rawValue: settings.defaultTimeSource) ?? .defaultValue,
            storage: photoStorage
        ) { [weak self] current, total, inserted, failureCount, currentURL in
            guard let self, self.isCurrentImportOperation(operationID) else { return }
            self.importProgress = ImportProgress(
                current: current,
                total: total,
                inserted: inserted,
                failureCount: failureCount,
                isImporting: true,
                currentFilename: currentURL?.lastPathComponent
            )
        }
        let result = await importer.importURLs(urls)
        guard isCurrentImportOperation(operationID) else { return }
        let failuresByURL = result.failures.reduce(into: [URL: String]()) {
            $0[$1.url] = $1.error.localizedDescription
        }
        let importedURLs = Set(result.importedURLs)
        let knownSkipped = Set(knownSkippedURLs)
        let entries = (urls + knownSkippedURLs).map { url -> ImportReport.Entry in
            if knownSkipped.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .skipped)
            }
            if let reason = failuresByURL[url] {
                return .init(filename: url.lastPathComponent, outcome: .failed, reason: reason)
            }
            if importedURLs.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .imported)
            }
            if result.cancelledURLs.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .cancelled)
            }
            return .init(filename: url.lastPathComponent, outcome: .skipped)
        }
        lastImportReport = ImportReport(startedAt: startedAt, entries: entries)
        importProgress = nil
        clearImportSessionContext()
        if result.wasCancelled || Task.isCancelled { return }
        Logger.importer.info(
            "Import session completed: imported=\(result.inserted, privacy: .public) skipped=\(result.skippedURLs.count, privacy: .public) failed=\(result.failureCount, privacy: .public)"
        )
        if result.inserted > 0 && result.hasFailures {
            dependencies.feedback.enqueueToast(
                Copy.importedPartial(inserted: result.inserted, failed: result.failureCount),
                .info,
                .normal,
                nil
            )
        } else if result.inserted > 0 {
            dependencies.feedback.enqueueToast(Copy.imported(result.inserted), .success, .normal, nil)
        }
        for (url, _) in result.failures where result.inserted == 0 {
            dependencies.feedback.presentError(GalleryError.importFailed(filename: url.lastPathComponent))
        }
    }
}
