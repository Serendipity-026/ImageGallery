//
//  ImportViewModel+Duplicates.swift
//  ImageGallery
//
//  Duplicate confirmation decisions for a pending import batch.
//

import Foundation

extension ImportViewModel {
    // MARK: - Duplicate detection

    func confirmSkipDuplicates() {
        let existing = Set(importDuplicateCheck?.existing ?? [])
        let newURLs = pendingImportURLs.filter { !existing.contains($0) }
        let skippedURLs = pendingImportURLs.filter { existing.contains($0) }
        importDuplicateCheck = nil
        pendingImportURLs = []
        if !newURLs.isEmpty {
            beginImportSession(for: newURLs + skippedURLs, preservingDownloadFailures: true)
            replaceImportTask { [weak self] operationID in
                await self?.importPhotos(
                    urls: newURLs,
                    operationID: operationID,
                    knownSkippedURLs: skippedURLs
                )
            }
        } else if !skippedURLs.isEmpty {
            lastImportReport = ImportReport(
                startedAt: importSessionStartedAt ?? .now,
                entries: sessionState.downloadFailures
                    + skippedURLs.map {
                        ImportReport.Entry(
                            filename: sessionState.webSources[$0]?.suggestedFilename ?? $0.lastPathComponent,
                            outcome: .skipped)
                    }, isWebImport: sessionState.isWebImport
            )
            clearImportSessionContext()
        }
    }

    func confirmImportAllDuplicates() {
        let allURLs = pendingImportURLs
        importDuplicateCheck = nil
        pendingImportURLs = []
        beginImportSession(for: allURLs, preservingDownloadFailures: true)
        replaceImportTask { [weak self] operationID in
            await self?.importPhotos(urls: allURLs, operationID: operationID)
        }
    }

    func cancelDuplicateImport() {
        importDuplicateCheck = nil
        pendingImportURLs = []
        finishCancelledImport(operationID: activeImportOperationID)
    }
}
