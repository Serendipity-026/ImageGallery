//
//  ImportViewModel+WebImport.swift
//  ImageGallery
//
//  Browser-extension image imports: one confirmed image or one confirmed batch.
//


import Foundation
import SwiftData

extension ImportViewModel {
    /// Imports one image explicitly chosen in a browser. The download is kept
    /// outside managed storage until the existing import validator accepts it.
    func importWebImage(_ request: WebImageImportRequest) {
        // Keep a reportable source even before a local download exists.
        beginImportSession(for: [request.imageURL])
        sessionState.isWebImport = true
        importProgress = ImportProgress(
            current: 0, total: 0, isImporting: true,
            currentFilename: request.suggestedFilename
        )
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            do {
                let localURL = try await self.webDownload(request)
                guard self.isCurrentImportOperation(operationID) else {
                    WebImageDownloadService.removeTemporaryFiles(in: [localURL])
                    return
                }
                guard !Task.isCancelled else {
                    WebImageDownloadService.removeTemporaryFiles(in: [localURL])
                    self.finishCancelledImport(operationID: operationID)
                    return
                }
                // This is still the same user session. Do not cancel its
                // task or reset its original start time when download ends.
                self.importSessionSourceURLs = [localURL]
                self.sessionState.webSources = [localURL: request]
                guard let modelContext = self.dependencies.context.modelContext() else {
                    WebImageDownloadService.removeTemporaryFiles(in: [localURL])
                    self.finishImportForMissingContext(operationID: operationID)
                    return
                }
                await self.runDuplicateCheckAndImport(
                    modelContext: modelContext,
                    urls: [localURL],
                    operationID: operationID
                )
            } catch is CancellationError {
                self.finishCancelledImport(operationID: operationID)
            } catch {
                // URLSession cancellation can arrive as URLError rather than
                // CancellationError, after a replacement session has begun.
                // Only the owning operation may clear shared UI/temp state.
                guard self.isCurrentImportOperation(operationID) else { return }
                if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                    self.finishCancelledImport(operationID: operationID)
                    return
                }
                self.lastImportReport = ImportReport(
                    startedAt: self.importSessionStartedAt ?? .now,
                    entries: [.init(filename: request.suggestedFilename, outcome: .failed, reason: WebImageDownloadService.failureReason(for: error), retryRequest: request)], isWebImport: true
                )
                self.importProgress = nil
                self.clearImportSessionContext()
            }
        }
    }

    /// Imports one user-confirmed batch in a single operation. Every request
    /// still goes through the same download and validation boundary; the batch
    /// only shares one confirmation and one import task.
    func importWebImages(_ requests: [WebImageImportRequest]) {
        guard !requests.isEmpty else { return }
        guard requests.count > 1 else {
            importWebImage(requests[0])
            return
        }

        beginImportSession(for: requests.map(\.imageURL))
        sessionState.isWebImport = true
        importProgress = ImportProgress(
            current: 0,
            total: requests.count,
            isImporting: true,
            currentFilename: requests[0].suggestedFilename
        )
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            var downloaded: [URL] = []
            var failedRequests: [WebImageImportRequest] = []
            downloaded.reserveCapacity(requests.count)

            for (index, request) in requests.enumerated() {
                guard self.isCurrentImportOperation(operationID) else {
                    WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                    return
                }
                guard !Task.isCancelled else {
                    WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                    self.finishCancelledImport(operationID: operationID)
                    return
                }

                self.importProgress = ImportProgress(
                    current: index + 1,
                    total: requests.count,
                    isImporting: true,
                    currentFilename: request.suggestedFilename
                )
                let localURL: URL
                do {
                    localURL = try await self.webDownload(request)
                } catch is CancellationError {
                    WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                    self.finishCancelledImport(operationID: operationID)
                    return
                } catch {
                    // URLSession cancellation can arrive as URLError rather
                    // than CancellationError, often after a replacement
                    // session has begun. Only the owning operation may clear
                    // shared UI/temp state; a stale task must not erase the
                    // progress or files belonging to its replacement.
                    guard self.isCurrentImportOperation(operationID) else {
                        WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                        return
                    }
                    if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                        WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                        self.finishCancelledImport(operationID: operationID)
                        return
                    }
                    failedRequests.append(request)
                    self.sessionState.downloadFailures.append(
                        ImportReport.Entry(filename: request.suggestedFilename, outcome: .failed, reason: WebImageDownloadService.failureReason(for: error), retryRequest: request)
                    )
                    if let index = self.importSessionSourceURLs.firstIndex(of: request.imageURL) {
                        self.importSessionSourceURLs.remove(at: index)
                    }
                    continue
                }
                guard self.isCurrentImportOperation(operationID), !Task.isCancelled else {
                    WebImageDownloadService.removeTemporaryFiles(in: downloaded + [localURL])
                    self.finishCancelledImport(operationID: operationID)
                    return
                }
                downloaded.append(localURL)
                self.sessionState.webSources[localURL] = request
            }

            guard self.isCurrentImportOperation(operationID) else {
                WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                return
            }
            if !failedRequests.isEmpty {
                if downloaded.isEmpty {
                    self.lastImportReport = ImportReport(
                        startedAt: self.importSessionStartedAt ?? .now,
                        entries: self.sessionState.downloadFailures, isWebImport: true
                    )
                    self.importProgress = nil
                    self.clearImportSessionContext()
                    return
                }
            }
            self.importSessionSourceURLs = downloaded
            guard let modelContext = self.dependencies.context.modelContext() else {
                WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                self.finishImportForMissingContext(operationID: operationID)
                return
            }
            await self.runDuplicateCheckAndImport(
                modelContext: modelContext,
                urls: downloaded,
                operationID: operationID
            )
        }
    }
}
