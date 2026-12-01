//
//  ImportViewModel+Session.swift
//  ImageGallery
//
//  User-visible import session bookkeeping: start, cancellation, and cleanup.
//


import Foundation

extension ImportViewModel {
    /// Begins one user-visible import session. The source and timestamp make
    /// cancellation as understandable as a completed import, while remaining
    /// scoped to this window's view model.
    func beginImportSession(for urls: [URL], preservingDownloadFailures: Bool = false) {
        if sessionState.isWebImport && !preservingDownloadFailures {
            NotificationCenter.default.post(name: .webImageImportFinished, object: nil)
        }
        // Replacement owns both task cancellation and source retirement.
        // Keep any source reused by the new request (duplicate confirmation
        // starts a new operation over the same downloaded temporary file).
        currentImportTask?.cancel()
        let retained = Set(urls)
        WebImageDownloadService.removeTemporaryFiles(in: importSessionSourceURLs.filter { !retained.contains($0) })
        importDuplicateCheck = nil
        pendingImportURLs = []
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        importSessionSourceURLs = urls
        importSessionStartedAt = .now
        if !preservingDownloadFailures {
            sessionState.destinationFolder = dependencies.context.currentFolder()
            sessionState.downloadFailures = []
            sessionState.webSources = [:]
            sessionState.isWebImport = false
        }
        lastImportReport = nil
    }

    /// Publishes a durable result for a request the user explicitly stopped.
    /// It intentionally does not run for a replaced operation: the current
    /// operation ID remains the authority against stale callbacks.
    func finishCancelledImport(operationID: UUID?) {
        guard isCurrentImportOperation(operationID) else { return }
        let entries = sessionState.downloadFailures + importSessionSourceURLs.map {
            ImportReport.Entry(filename: sessionState.webSources[$0]?.suggestedFilename ?? $0.lastPathComponent, outcome: .cancelled)
        }
        if !entries.isEmpty {
            lastImportReport = ImportReport(
                startedAt: importSessionStartedAt ?? .now,
                entries: entries, isWebImport: sessionState.isWebImport
            )
        }
        importProgress = nil
        importDuplicateCheck = nil
        pendingImportURLs = []
        clearImportSessionContext()
    }

    func clearImportSessionContext() {
        let wasWebImport = sessionState.isWebImport
        WebImageDownloadService.removeTemporaryFiles(in: importSessionSourceURLs)
        importSessionSourceURLs = []
        importSessionStartedAt = nil
        sessionState.destinationFolder = nil
        sessionState.downloadFailures = []
        sessionState.webSources = [:]
        sessionState.isWebImport = false
        if wasWebImport {
            NotificationCenter.default.post(name: .webImageImportFinished, object: nil)
        }
    }
}
