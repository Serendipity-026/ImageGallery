//
//  ImportViewModel+Core.swift
//  ImageGallery
//
//  Core import flow: source selection, bookmark handling, duplicate checks,
//  cancellation, and actual import execution.
//
//  关联字段 (主 file + extension):
//    - core / settings / enqueueToastHandler (主 file back-ref)
//    - importProgress / importDuplicateCheck / pendingImportURLs / currentImportTask
//      (ImportViewModel+Properties.swift)
//    - core?.present(GalleryError) (ContentViewModel+Error.swift)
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
                Logger.app.error("importLocationBookmark withAccess 抛未预期错误: \(String(describing: error), privacy: .public)")
            }
        } else if settings.defaultImportLocation != nil {
            // Legacy string without bookmark usually means migration failed; clear and prompt user.
            settings.defaultImportLocation = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .missing))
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
            core?.present(GalleryError.importLocationUnavailable(reason: .stale))
        case .noPermission:
            // Keep bookmark; permission may be restored by reboot or system settings.
            core?.present(GalleryError.importLocationUnavailable(reason: .permissionDenied))
        case .invalidData:
            // Corrupt bookmark data cannot recover.
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .invalidData))
        case .unknown:
            // Keep bookmark; a later attempt may succeed.
            core?.present(GalleryError.importLocationUnavailable(reason: .unknown))
        @unknown default:
            core?.present(GalleryError.importLocationUnavailable(reason: .unknown))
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
        replaceImportTask { [weak self] operationID in
            guard let self, let modelContext = self.core?.modelContext else {
                Logger.app.warning("runImportWithDuplicateCheck modelContext=nil — this should not happen")
                return
            }
            await self.runDuplicateCheckAndImport(
                modelContext: modelContext,
                urls: urls,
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
        guard !Task.isCancelled, isCurrentImportOperation(operationID) else { return }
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
        currentImportTask = nil
        activeImportOperationID = nil
        importProgress = nil
        enqueueToastHandler(Copy.importCancelled, .info, .normal, nil)
    }

    // MARK: - 重复检测

    func confirmSkipDuplicates() {
        let existing = Set(importDuplicateCheck?.existing ?? [])
        let newURLs = pendingImportURLs.filter { !existing.contains($0) }
        importDuplicateCheck = nil
        pendingImportURLs = []
        if !newURLs.isEmpty {
            replaceImportTask { [weak self] operationID in
                await self?.importPhotos(urls: newURLs, operationID: operationID)
            }
        }
    }

    func confirmImportAllDuplicates() {
        let allURLs = pendingImportURLs
        importDuplicateCheck = nil
        pendingImportURLs = []
        replaceImportTask { [weak self] operationID in
            await self?.importPhotos(urls: allURLs, operationID: operationID)
        }
    }

    func cancelDuplicateImport() {
        importDuplicateCheck = nil
        pendingImportURLs = []
    }

    // MARK: - 实际导入

    /// Performs the actual async import and records the import report.
    func importPhotos(urls: [URL], operationID: UUID? = nil) async {
        let startedAt = Date()
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        guard let modelContext = core?.modelContext else {
            return
        }
        let importer = ImageImporter(
            modelContext: modelContext,
            folder: core?.grid.currentFolder
        ) { [weak self] current, total, inserted, failureCount, currentURL in
            guard let self, self.isCurrentImportOperation(operationID) else { return }
            self.importProgress = ImportProgress(
                current: current, total: total,
                inserted: inserted, failureCount: failureCount,
                isImporting: true,
                currentFilename: currentURL?.lastPathComponent
            )
        }
        let result = await importer.importURLs(urls)
        guard !Task.isCancelled, isCurrentImportOperation(operationID) else { return }
        let failuresByURL = result.failures.reduce(into: [URL: String]()) {
            $0[$1.url] = $1.error.localizedDescription
        }
        let importedURLs = Set(result.importedURLs)
        let entries = urls.map { url -> ImportReport.Entry in
            if let reason = failuresByURL[url] {
                return .init(filename: url.lastPathComponent, outcome: .failed, reason: reason)
            }
            if importedURLs.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .imported)
            }
            if result.cancelledURLs.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .cancelled)
            }
            return .init(
                filename: url.lastPathComponent,
                outcome: .skipped
            )
        }
        lastImportReport = ImportReport(startedAt: startedAt, entries: entries)
        importProgress = nil
        if result.wasCancelled { return }
        Logger.importer.info(
            "Import session completed: imported=\(result.inserted, privacy: .public) skipped=\(result.skippedURLs.count, privacy: .public) failed=\(result.failureCount, privacy: .public)"
        )
        if result.inserted > 0 && result.hasFailures {
            enqueueToastHandler(Copy.importedPartial(inserted: result.inserted, failed: result.failureCount), .info, .normal, nil)
        } else if result.inserted > 0 {
            enqueueToastHandler(Copy.imported(result.inserted), .success, .normal, nil)
        }
        // Full failure is routed through the shared error presenter.
        for (url, _) in result.failures where result.inserted == 0 {
            core?.present(GalleryError.importFailed(filename: url.lastPathComponent))
        }
    }

    private func replaceImportTask(
        _ operation: @escaping @MainActor (UUID) async -> Void
    ) {
        currentImportTask?.cancel()
        let operationID = UUID()
        activeImportOperationID = operationID
        currentImportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await operation(operationID)
            guard self.isCurrentImportOperation(operationID) else { return }
            self.currentImportTask = nil
            self.activeImportOperationID = nil
        }
    }

    private func isCurrentImportOperation(_ operationID: UUID) -> Bool {
        activeImportOperationID == operationID
    }

    /// Direct callers (for example the isolated UI-test fixture) do not own a
    /// ViewModel task. They remain valid unless a task-specific ID was given.
    private func isCurrentImportOperation(_ operationID: UUID?) -> Bool {
        guard let operationID else { return true }
        return isCurrentImportOperation(operationID)
    }
}
