//
//  GridViewModel+Export.swift
//  ImageGallery
//
//  Batch export entry points. The copy loop, progress and cancellation live in
//  GridExportSession; this extension only resolves the selection and presents
//  the destination panel.
//

import AppKit
import Foundation

extension GridViewModel {
    /// Batch export. After the user picks a directory, files are copied one by one on a background task and the main thread only updates progress.
    func batchExport() {
        guard !exportSession.isRunning else { return }
        let photosToExport = selectedPhotosInVisible
        guard !photosToExport.isEmpty else { return }
        // 1) Present the directory chooser panel
        guard let destDir = runExportPanel() else { return }
        // 2) Copy asynchronously in the background and update progress per file
        exportSession.start(
            photos: photosToExport,
            destination: destDir,
            actions: dependencies.actions
        )
    }

    /// Cancels the current export. Files already being copied finish; files not yet started are skipped.
    func cancelExport() {
        exportSession.cancel()
    }

    /// Presents an NSOpenPanel for the user to choose the export directory.
    /// - Returns nil when the user cancels
    /// - canChooseDirectories + canCreateDirectories: standard macOS export panel
    private func runExportPanel() -> URL? {
        let panel = NSOpenPanel()
        panel.title = Copy.Batch.exportPanelTitle
        panel.prompt = Copy.Batch.exportPanelPrompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }
}
