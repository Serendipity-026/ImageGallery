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
    /// 批量导出。选择目录后，在后台逐张复制文件，主线程只更新进度。
    func batchExport() {
        guard !exportSession.isRunning else { return }
        let photosToExport = selectedPhotosInVisible
        guard !photosToExport.isEmpty else { return }
        // 1) 弹目录选择 panel
        guard let destDir = runExportPanel() else { return }
        // 2) 后台异步复制，逐张更新进度
        exportSession.start(
            photos: photosToExport,
            destination: destDir,
            actions: dependencies.actions
        )
    }

    /// 取消当前导出。已开始复制的文件会完成，未开始的文件会停止。
    func cancelExport() {
        exportSession.cancel()
    }

    /// 弹 NSOpenPanel 让用户选导出目录。
    /// - 返回 nil 表示用户取消
    /// - canChooseDirectories + canCreateDirectories: macOS 标准 export panel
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
