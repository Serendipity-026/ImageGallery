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
        var importer = makeImageImporter(modelContext: modelContext, operationID: operationID)
        importer.webSources = sessionState.webSources
        let result = await importer.importURLs(urls)
        guard isCurrentImportOperation(operationID) else { return }
        let entries = makeImportReportEntries(
            result: result,
            requestedURLs: urls,
            knownSkippedURLs: knownSkippedURLs,
            importer: importer
        )
        lastImportReport = ImportReport(startedAt: startedAt, entries: entries, isWebImport: sessionState.isWebImport)
        importProgress = nil
        clearImportSessionContext()
        if result.wasCancelled || Task.isCancelled { return }
        Logger.importer.info(
            "Import session completed: imported=\(result.inserted, privacy: .public) skipped=\(result.skippedURLs.count, privacy: .public) failed=\(result.failureCount, privacy: .public)"
        )
    }

    private func makeImageImporter(modelContext: ModelContext, operationID: UUID?) -> ImageImporter {
        ImageImporter(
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
    }

    private func makeImportReportEntries(
        result: ImportResult,
        requestedURLs: [URL],
        knownSkippedURLs: [URL],
        importer: ImageImporter
    ) -> [ImportReport.Entry] {
        // The importer expands directories and pairs RAW sidecars. Report its
        // actual outcomes, preserving each occurrence even for repeated URLs.
        func filename(_ url: URL) -> String {
            sessionState.webSources[url]?.suggestedFilename ?? url.lastPathComponent
        }
        var entries = sessionState.downloadFailures
        for (url, error) in result.failures {
            entries.append(.init(filename: filename(url), outcome: .failed,
                                 reason: error.localizedDescription, retryRequest: sessionState.webSources[url]))
        }
        for url in result.importedURLs {
            entries.append(.init(filename: filename(url), outcome: .imported))
        }
        for url in result.skippedURLs + knownSkippedURLs {
            entries.append(.init(filename: filename(url), outcome: .skipped))
        }
        // Explicitly chosen unsupported files are filtered before processing.
        for url in requestedURLs where !importer.supportedExtensions.contains(url.pathExtension.lowercased())
            && !url.hasDirectoryPath && (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true {
            entries.append(.init(filename: filename(url), outcome: .skipped))
        }
        for url in result.cancelledURLs {
            entries.append(.init(filename: filename(url), outcome: .cancelled))
        }
        return entries
    }
}
