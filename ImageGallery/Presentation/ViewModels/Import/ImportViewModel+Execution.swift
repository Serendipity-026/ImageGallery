//
//  ImportViewModel+Execution.swift
//  ImageGallery
//

import Foundation
import SwiftData
import os

extension ImportViewModel {
    /// Performs the actual async import and records the import report.
    func importPhotos(
        urls: [URL],
        operationID: UUID? = nil,
        knownSkippedURLs: [URL] = []
    ) async {
        guard isCurrentImportOperation(operationID) else { return }
        let startedAt = importSessionStartedAt ?? Date()
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        guard let modelContext = dependencies.context.modelContext() else {
            finishImportForMissingContext(operationID: operationID)
            return
        }
        var importer = ImageImporter(
            modelContext: modelContext,
            folder: operationID == nil
                ? dependencies.context.currentFolder()
                : sessionState.destinationFolder.flatMap { $0.modelContext === modelContext ? $0 : nil },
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
                currentFilename: currentURL.map { self.sessionState.webSources[$0]?.suggestedFilename ?? $0.lastPathComponent }
            )
        }
        importer.webSources = sessionState.webSources
        let result = await importer.importURLs(urls)
        guard isCurrentImportOperation(operationID) else { return }
        let failuresByURL = result.failures.reduce(into: [URL: String]()) {
            $0[$1.url] = $1.error.localizedDescription
        }
        let importedURLs = Set(result.importedURLs)
        let knownSkipped = Set(knownSkippedURLs)
        let entries = (urls + knownSkippedURLs).map { url -> ImportReport.Entry in
            let filename = sessionState.webSources[url]?.suggestedFilename ?? url.lastPathComponent
            if knownSkipped.contains(url) {
                return .init(filename: filename, outcome: .skipped)
            }
            if let reason = failuresByURL[url] {
                return .init(filename: filename, outcome: .failed, reason: reason, retryRequest: sessionState.webSources[url])
            }
            if importedURLs.contains(url) {
                return .init(filename: filename, outcome: .imported)
            }
            if result.cancelledURLs.contains(url) {
                return .init(filename: filename, outcome: .cancelled)
            }
            return .init(filename: filename, outcome: .skipped)
        }
        lastImportReport = ImportReport(startedAt: startedAt, entries: sessionState.downloadFailures + entries, isWebImport: sessionState.isWebImport)
        importProgress = nil
        clearImportSessionContext()
        if result.wasCancelled || Task.isCancelled { return }
        Logger.importer.info(
            "Import session completed: imported=\(result.inserted, privacy: .public) skipped=\(result.skippedURLs.count, privacy: .public) failed=\(result.failureCount, privacy: .public)"
        )

    }
}
