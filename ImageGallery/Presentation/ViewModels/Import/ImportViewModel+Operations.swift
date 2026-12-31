//
//  ImportViewModel+Operations.swift
//  ImageGallery
//
//  Import operation lifecycle: duplicate detection, task replacement,
//  cancellation, and window teardown.
//


import Foundation
import SwiftData
import os

extension ImportViewModel {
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

    /// Performs duplicate check and either opens the duplicate dialog or imports directly.
    func runDuplicateCheckAndImport(
        modelContext: ModelContext,
        urls: [URL],
        operationID: UUID
    ) async {
        guard isCurrentImportOperation(operationID) else { return }
        importProgress = ImportProgress(phase: .checkingDuplicates, total: urls.count, isImporting: true)
        let check = await ImageImporter.checkDuplicatesAsync(
            newURLs: urls,
            in: modelContext
        ) { [weak self] current, total in
            guard let self, self.isCurrentImportOperation(operationID) else { return }
            let url = current > 0 && current <= urls.count ? urls[current - 1] : nil
            self.importProgress = ImportProgress(
                phase: .checkingDuplicates, current: current, total: total, isImporting: true,
                currentFilename: url.map { self.sessionState.webSources[$0]?.suggestedFilename ?? $0.lastPathComponent }
            )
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

    /// A window can outlive its SwiftData attachment during scene teardown.
    /// Only the active operation may clear visible progress; an earlier task
    /// must never erase the state belonging to a replacement import.
    func finishImportForMissingContext(operationID: UUID?) {
        guard isCurrentImportOperation(operationID) else { return }
        importProgress = nil
        clearImportSessionContext()
        dependencies.feedback.presentError(GalleryError.storageUnavailable)
    }
}
