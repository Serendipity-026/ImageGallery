//
//  GridViewModel+Export.swift
//  ImageGallery
//
//  Batch export operations for selected photos.
//

import AppKit
import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// 批量导出。
    func batchExport() {
        let photosToExport = selectedPhotosInVisible
        guard !photosToExport.isEmpty else { return }
        // 1) 弹目录选择 panel
        guard let destDir = runExportPanel() else { return }
        // 2) copy 每张照片 + toast 汇总
        executeExportCopy(photos: photosToExport, destDir: destDir)
    }

    /// 弹 NSOpenPanel 让用户选导出目录。
    /// - 返回 nil 表示用户取消
    /// - canChooseDirectories + canCreateDirectories: macOS 标准 export panel
    private func runExportPanel() -> URL? {
        let panel = NSOpenPanel()
        panel.title = Copy.exportPanelTitle
        panel.prompt = Copy.exportPanelPrompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// 实际 copy 文件到 destDir。
    /// - per-photo try, 失败 toast (单 photo), 成功累计 successCount
    /// - 末尾弹汇总 toast
    private func executeExportCopy(photos: [Photo], destDir: URL) {
        var successCount = 0
        for photo in photos {
            let destURL = destDir.appendingPathComponent(photo.filename)
            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    let uniqueDest = uniqueDestinationForBatchExport(for: destURL)
                    try FileManager.default.copyItem(at: photo.fileURL, to: uniqueDest)
                } else {
                    try FileManager.default.copyItem(at: photo.fileURL, to: destURL)
                }
                successCount += 1
            } catch {
                dependencies.actions.presentError(GalleryError.exportFailed(filename: photo.filename))
            }
        }
        if successCount > 0 {
            dependencies.actions.enqueueToastAction(
                Copy.exported(successCount),
                .success,
                .normal,
                ToastAction(
                    title: Copy.revealInFinder,
                    accessibilityIdentifier: "toastRevealExportDestination",
                    handler: { NSWorkspace.shared.activateFileViewerSelecting([destDir]) }
                )
            )
        }
    }

    /// 避免导出时文件名冲突
    func uniqueDestinationForBatchExport(for url: URL) -> URL {
        let dir = url.deletingLastPathComponent()
        let baseName = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var counter = 1
        while true {
            let newName = ext.isEmpty ? "\(baseName)_\(counter)" : "\(baseName)_\(counter).\(ext)"
            let candidate = dir.appendingPathComponent(newName)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }
}
