//
//  ImportViewModel+WebImport.swift
//  ImageGallery
//
//  Browser-extension image imports: one confirmed image or one confirmed batch.
//


import Foundation
import SwiftData
import ImageIO
import UniformTypeIdentifiers

extension ImportViewModel {
    func importWebPage(_ request: WebPageImportRequest, sessionID: UUID = UUID()) {
        beginImportSession(for: [request.pageURL])
        sessionState.webSessionID = sessionID
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            var cover: Data?
            if let coverURL = request.coverURL, let imageRequest = WebImageImportRequest(imageURL: coverURL) {
                do {
                    let downloaded = try await self.webDownload(imageRequest)
                    defer { WebImageDownloadService.removeTemporaryFiles(in: [downloaded]) }
                    cover = Self.webCoverData(at: downloaded)
                } catch is CancellationError {
                    self.finishCancelledImport(operationID: operationID); return
                } catch {
                    // A restricted or unavailable cover must not prevent saving the link.
                }
            }
            guard self.isCurrentImportOperation(operationID), !Task.isCancelled else {
                self.finishCancelledImport(operationID: operationID); return
            }
            do {
                let base = try WebImageDownloadService.prepareTemporaryDirectory()
                let directory = base.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                let invalid = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\:"))
                let cleaned = String(request.title.unicodeScalars.map { invalid.contains($0) ? "_" : Character($0) }).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
                let filename = String((cleaned.isEmpty ? (request.pageURL.host ?? "网页") : cleaned).prefix(100))
                let file = directory.appendingPathComponent(filename).appendingPathExtension("webloc")
                self.importSessionSourceURLs = [file]
                var plist: [String: Any] = ["URL": request.pageURL.absoluteString]
                if let cover { plist["ImageGalleryCover"] = cover }
                let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
                try data.write(to: file, options: .atomic)
                guard let context = self.dependencies.context.modelContext() else {
                    self.finishImportForMissingContext(operationID: operationID); return
                }
                await self.runDuplicateCheckAndImport(modelContext: context, urls: [file], operationID: operationID)
            } catch {
                guard self.isCurrentImportOperation(operationID) else { return }
                self.lastImportReport = ImportReport(startedAt: self.importSessionStartedAt ?? .now, entries: [.init(filename: request.title, outcome: .failed, reason: String(localized: "webPageSaveFailed", defaultValue: "无法保存网页链接。请回到浏览器重新收藏此网页。"))], isWebImport: true)
                self.importProgress = nil
                self.clearImportSessionContext()
            }
        }
    }

    private static func webCoverData(at url: URL) -> Data? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 256] as CFDictionary) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.6] as CFDictionary)
        guard CGImageDestinationFinalize(destination), data.length <= 48_000 else { return nil }
        return data as Data
    }
    /// Imports one image explicitly chosen in a browser. The download is kept
    /// outside managed storage until the existing import validator accepts it.
    func importWebImage(_ request: WebImageImportRequest, sessionID: UUID = UUID()) {
        // Keep a reportable source even before a local download exists.
        beginImportSession(for: [request.imageURL])
        sessionState.webSessionID = sessionID
        importProgress = ImportProgress(
            phase: .downloading,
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

    private enum WebBatchItemOutcome {
        case downloaded(URL)
        /// The download failed; the request is recorded for the report.
        case failed(reason: String)
        /// The operation was cancelled or superseded; temp files were removed.
        case cancelled
        /// The operation is no longer current; temp files were removed quietly.
        case abandoned
    }

    /// Imports one user-confirmed batch in a single operation. Every request
    /// still goes through the same download and validation boundary; the batch
    /// only shares one confirmation and one import task.
    func importWebImages(_ requests: [WebImageImportRequest], sessionID: UUID = UUID()) {
        guard !requests.isEmpty else { return }
        guard requests.count > 1 else {
            importWebImage(requests[0], sessionID: sessionID)
            return
        }

        beginImportSession(for: requests.map(\.imageURL))
        sessionState.webSessionID = sessionID
        importProgress = ImportProgress(
            phase: .downloading,
            current: 0,
            total: requests.count,
            isImporting: true,
            currentFilename: requests[0].suggestedFilename
        )
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            await self.runWebImageBatch(requests, operationID: operationID)
        }
    }

    private func runWebImageBatch(_ requests: [WebImageImportRequest], operationID: UUID) async {
        var downloaded: [URL] = []
        var failedRequests: [WebImageImportRequest] = []
        downloaded.reserveCapacity(requests.count)

        for (index, request) in requests.enumerated() {
            let outcome = await downloadWebBatchItem(
                request, index: index, total: requests.count, operationID: operationID, downloaded: downloaded
            )
            switch outcome {
            case let .downloaded(localURL):
                downloaded.append(localURL)
                sessionState.webSources[localURL] = request
            case let .failed(reason):
                failedRequests.append(request)
                sessionState.downloadFailures.append(
                    ImportReport.Entry(filename: request.suggestedFilename, outcome: .failed, reason: reason, retryRequest: request)
                )
                if let index = importSessionSourceURLs.firstIndex(of: request.imageURL) {
                    importSessionSourceURLs.remove(at: index)
                }
            case .cancelled, .abandoned:
                return
            }
        }

        guard isCurrentImportOperation(operationID) else {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded)
            return
        }
        if !failedRequests.isEmpty, downloaded.isEmpty {
            lastImportReport = ImportReport(
                startedAt: importSessionStartedAt ?? .now,
                entries: sessionState.downloadFailures, isWebImport: true
            )
            importProgress = nil
            clearImportSessionContext()
            return
        }
        importSessionSourceURLs = downloaded
        guard let modelContext = dependencies.context.modelContext() else {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded)
            finishImportForMissingContext(operationID: operationID)
            return
        }
        await runDuplicateCheckAndImport(
            modelContext: modelContext,
            urls: downloaded,
            operationID: operationID
        )
    }

    /// Downloads one batch entry. Every early return removes the temp files
    /// collected so far; cancellation also clears shared import state.
    private func downloadWebBatchItem(
        _ request: WebImageImportRequest,
        index: Int,
        total: Int,
        operationID: UUID,
        downloaded: [URL]
    ) async -> WebBatchItemOutcome {
        guard isCurrentImportOperation(operationID) else {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded)
            return .abandoned
        }
        guard !Task.isCancelled else {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded)
            finishCancelledImport(operationID: operationID)
            return .cancelled
        }

        importProgress = ImportProgress(
            phase: .downloading, current: index,
            total: total,
            isImporting: true,
            currentFilename: request.suggestedFilename
        )
        let localURL: URL
        do {
            localURL = try await webDownload(request)
        } catch is CancellationError {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded)
            finishCancelledImport(operationID: operationID)
            return .cancelled
        } catch {
            // URLSession cancellation can arrive as URLError rather
            // than CancellationError, often after a replacement
            // session has begun. Only the owning operation may clear
            // shared UI/temp state; a stale task must not erase the
            // progress or files belonging to its replacement.
            guard isCurrentImportOperation(operationID) else {
                WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                return .abandoned
            }
            if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                finishCancelledImport(operationID: operationID)
                return .cancelled
            }
            return .failed(reason: WebImageDownloadService.failureReason(for: error))
        }
        guard isCurrentImportOperation(operationID), !Task.isCancelled else {
            WebImageDownloadService.removeTemporaryFiles(in: downloaded + [localURL])
            finishCancelledImport(operationID: operationID)
            return .cancelled
        }
        return .downloaded(localURL)
    }
}
