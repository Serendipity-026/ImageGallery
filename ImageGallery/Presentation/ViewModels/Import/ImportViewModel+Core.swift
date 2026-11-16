//
//  ImportViewModel+Core.swift
//  ImageGallery
//
//  Core import flow: source selection, bookmark handling, duplicate checks,
//  cancellation, and actual import execution.
//
//  关联字段 (主 file + extension):
//    - dependencies / settings
//    - importProgress / importDuplicateCheck / pendingImportURLs / currentImportTask
//      (ImportViewModel+Properties.swift)
//    - dependencies.feedback.presentError(GalleryError)
//    - NSOpenPanel / SecurityScopedBookmark / ImageImporter
//

import Foundation
import SwiftUI
import SwiftData
import ImageIO
import UniformTypeIdentifiers
import os
import AppKit

extension ImportViewModel {

    // MARK: - 启动导入

    /// 拖拽到 ContentView 时的入口；不弹 NSOpenPanel。
    func handleDropImport(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // 跟 startImport 一样收集 + 跑 duplicate check
        // urls 已经是 leaf files, 不需要 collectImageURLs 递归
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: urls)
    }

    /// Imports one image explicitly chosen in a browser. The download is kept
    /// outside managed storage until the existing import validator accepts it.
    func importWebImage(_ request: WebImageImportRequest) {
        // Keep a reportable source even before a local download exists.
        beginImportSession(for: [request.imageURL])
        importProgress = ImportProgress(
            current: 0, total: 0, isImporting: true,
            currentFilename: request.suggestedFilename
        )
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            do {
                let localURL = try await WebImageDownloadService.download(request)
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
                self.importProgress = nil
                self.clearImportSessionContext()
                self.dependencies.feedback.presentError(
                    GalleryError.importFailed(filename: request.suggestedFilename)
                )
            }
        }
    }

    /// 启动导入；优先用 security-scoped bookmark，失败时 fallback 到 NSOpenPanel。
    func startImport() {
        // XCUITest launch arg bypasses NSOpenPanel.
        if let dir = uitestImportDirectory {
            let urls = collectImageURLs(in: dir)
            if !urls.isEmpty {
                importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
                runImportWithDuplicateCheck(urls: urls)
            }
            return
        }

        // Sandbox import locations must use bookmark access; absolute paths are fallback-only.
        if let bookmarkData = settings.importLocationBookmark {
            do {
                let urls = try SecurityScopedBookmark.withAccess(bookmarkData) { url in
                    collectImageURLs(in: url.path)
                }
                if !urls.isEmpty {
                    // Cache resolved path for SettingsView display.
                    if let resolved = try? SecurityScopedBookmark.resolve(data: bookmarkData) {
                        settings.importLocationResolvedPath = resolved.url.path
                    }
                    importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
                    runImportWithDuplicateCheck(urls: urls)
                    return
                }
                // 目录存在但无图片 — 走 NSOpenPanel 让用户选别的
            } catch let error as SecurityScopedBookmarkError {
                handleBookmarkError(error)
            } catch {
                Logger.app.error("importLocationBookmark withAccess 抛未预期错误: \(String(describing: error), privacy: .private)")
            }
        } else if settings.defaultImportLocation != nil {
            // Legacy string without bookmark usually means migration failed; clear and prompt user.
            settings.defaultImportLocation = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .missing))
        }

        let panel = NSOpenPanel()
        panel.title = Copy.importPanelTitle
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image]

        guard panel.runModal() == .OK else { return }

        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: panel.urls)
    }

    /// Handles bookmark errors and decides whether to clear or retain the saved bookmark.
    private func handleBookmarkError(_ error: SecurityScopedBookmarkError) {
        switch error {
        case .stale:
            // The URL changed; clear bookmark so the user can pick a new location.
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .stale))
        case .noPermission:
            // Keep bookmark; permission may be restored by reboot or system settings.
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .permissionDenied))
        case .invalidData:
            // Corrupt bookmark data cannot recover.
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .invalidData))
        case .unknown:
            // Keep bookmark; a later attempt may succeed.
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .unknown))
        @unknown default:
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .unknown))
        }
    }

    // XCUITest launch arg helper.
    private var uitestImportDirectory: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    // Reads image URLs from an XCUITest import directory.
    private func collectImageURLs(in dirPath: String) -> [URL] {
        let dir = URL(fileURLWithPath: dirPath)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        return contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
    }

    /// Runs duplicate detection before importing.
    func runImportWithDuplicateCheck(urls: [URL]) {
        beginImportSession(for: urls)
        replaceImportTask { [weak self] operationID in
            guard let self, let modelContext = self.dependencies.context.modelContext() else {
                Logger.app.warning("runImportWithDuplicateCheck modelContext=nil — this should not happen")
                self?.finishImportForMissingContext(operationID: operationID)
                return
            }
            await self.runDuplicateCheckAndImport(
                modelContext: modelContext,
                urls: urls,
                operationID: operationID
            )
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
        importProgress = ImportProgress(
            current: 0,
            total: requests.count,
            isImporting: true,
            currentFilename: requests[0].suggestedFilename
        )
        replaceImportTask { [weak self] operationID in
            guard let self else { return }
            var downloaded: [URL] = []
            downloaded.reserveCapacity(requests.count)

            for request in requests {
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
                    current: downloaded.count + 1,
                    total: requests.count,
                    isImporting: true,
                    currentFilename: request.suggestedFilename
                )
                let localURL: URL
                do {
                    localURL = try await WebImageDownloadService.download(request)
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
                    WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                    guard self.isCurrentImportOperation(operationID) else { return }
                    if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                        self.finishCancelledImport(operationID: operationID)
                        return
                    }
                    self.importProgress = nil
                    self.clearImportSessionContext()
                    self.dependencies.feedback.presentError(
                        GalleryError.importFailed(filename: request.suggestedFilename)
                    )
                    return
                }
                downloaded.append(localURL)
            }

            guard self.isCurrentImportOperation(operationID) else {
                WebImageDownloadService.removeTemporaryFiles(in: downloaded)
                return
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

    /// Performs duplicate check and either opens the duplicate dialog or imports directly.
    private func runDuplicateCheckAndImport(
        modelContext: ModelContext,
        urls: [URL],
        operationID: UUID
    ) async {
        let check = await ImageImporter.checkDuplicatesAsync(
            newURLs: urls,
            in: modelContext
        ) { [weak self] current, total in
            guard let self, self.isCurrentImportOperation(operationID) else { return }
            self.importProgress = ImportProgress(current: current, total: total, isImporting: true)
        }
        guard isCurrentImportOperation(operationID) else { return }
        guard !Task.isCancelled else {
            finishCancelledImport(operationID: operationID)
            return
        }
        importProgress = nil
        if check.hasDuplicates {
            pendingImportURLs = urls
            importDuplicateCheck = check
        } else {
            await importPhotos(urls: urls, operationID: operationID)
        }
    }

    /// Cancels the active import task and reports cancellation once.
    func cancelImport() {
        guard currentImportTask != nil else { return }
        currentImportTask?.cancel()
        // Keep the token and task until their final callback publishes an
        // accurate report. Clearing them here used to discard the result and
        // made a cancelled import look as though it simply vanished.
        if var progress = importProgress {
            progress.isCancelling = true
            importProgress = progress
        }
    }

    /// Imports belong to their owning main-window model. When that window is
    /// torn down, cancel every in-flight stage without presenting a user-facing
    /// cancellation message for a window that no longer exists. This is
    /// intentionally idempotent because SwiftUI may deliver more than one
    /// disappearance event while a scene is being released.
    func stopForWindowTeardown() {
        currentImportTask?.cancel()
        currentImportTask = nil
        activeImportOperationID = nil
        importProgress = nil
        importDuplicateCheck = nil
        pendingImportURLs = []
        clearImportSessionContext()
    }

    // MARK: - 重复检测

    func confirmSkipDuplicates() {
        let existing = Set(importDuplicateCheck?.existing ?? [])
        let newURLs = pendingImportURLs.filter { !existing.contains($0) }
        let skippedURLs = pendingImportURLs.filter { existing.contains($0) }
        importDuplicateCheck = nil
        pendingImportURLs = []
        if !newURLs.isEmpty {
            beginImportSession(for: newURLs + skippedURLs)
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
                entries: skippedURLs.map {
                    ImportReport.Entry(filename: $0.lastPathComponent, outcome: .skipped)
                }
            )
            clearImportSessionContext()
        }
    }

    func confirmImportAllDuplicates() {
        let allURLs = pendingImportURLs
        importDuplicateCheck = nil
        pendingImportURLs = []
        beginImportSession(for: allURLs)
        replaceImportTask { [weak self] operationID in
            await self?.importPhotos(urls: allURLs, operationID: operationID)
        }
    }

    func cancelDuplicateImport() {
        importDuplicateCheck = nil
        pendingImportURLs = []
        finishCancelledImport(operationID: activeImportOperationID)
    }

    func replaceImportTask(
        _ operation: @escaping @MainActor (UUID) async -> Void
    ) {
        currentImportTask?.cancel()
        let operationID = UUID()
        activeImportOperationID = operationID
        currentImportTask = Task { @MainActor [weak self] in
            guard let self, self.isCurrentImportOperation(operationID) else { return }
            if Task.isCancelled {
                self.finishCancelledImport(operationID: operationID)
            } else {
                await operation(operationID)
            }
            guard self.isCurrentImportOperation(operationID) else { return }
            self.currentImportTask = nil
            self.activeImportOperationID = nil
        }
    }

    func isCurrentImportOperation(_ operationID: UUID) -> Bool {
        activeImportOperationID == operationID
    }

    /// Direct callers (for example the isolated UI-test fixture) do not own a
    /// ViewModel task. They remain valid unless a task-specific ID was given.
    func isCurrentImportOperation(_ operationID: UUID?) -> Bool {
        guard let operationID else { return true }
        return isCurrentImportOperation(operationID)
    }

    /// A window can outlive its SwiftData attachment during scene teardown.
    /// Only the active operation may clear visible progress; an earlier task
    /// must never erase the state belonging to a replacement import.
    func finishImportForMissingContext(operationID: UUID?) {
        guard isCurrentImportOperation(operationID) else { return }
        importProgress = nil
        clearImportSessionContext()
        dependencies.feedback.presentError(GalleryError.storageUnavailable)
    }

    /// Begins one user-visible import session. The source and timestamp make
    /// cancellation as understandable as a completed import, while remaining
    /// scoped to this window's view model.
    func beginImportSession(for urls: [URL]) {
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
        lastImportReport = nil
    }

    /// Publishes a durable result for a request the user explicitly stopped.
    /// It intentionally does not run for a replaced operation: the current
    /// operation ID remains the authority against stale callbacks.
    func finishCancelledImport(operationID: UUID?) {
        guard isCurrentImportOperation(operationID) else { return }
        let entries = importSessionSourceURLs.map {
            ImportReport.Entry(filename: $0.lastPathComponent, outcome: .cancelled)
        }
        if !entries.isEmpty {
            lastImportReport = ImportReport(
                startedAt: importSessionStartedAt ?? .now,
                entries: entries
            )
        }
        importProgress = nil
        importDuplicateCheck = nil
        pendingImportURLs = []
        clearImportSessionContext()
    }

    func clearImportSessionContext() {
        WebImageDownloadService.removeTemporaryFiles(in: importSessionSourceURLs)
        importSessionSourceURLs = []
        importSessionStartedAt = nil
    }
}
