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

// MARK: - ExportProgress

/// 批量导出进行中的进度，驱动主窗口的导出进度 banner。
/// 结构与 `ImportProgress` 对齐，但只保留导出需要的成功 / 失败计数。
struct ExportProgress: Equatable, Sendable {
    var current: Int = 0
    var total: Int = 0
    var successCount: Int = 0
    var failureCount: Int = 0
    /// The user asked to stop. Keep the progress surface visible until the
    /// active task has stopped scheduling new copies.
    var isCancelling: Bool = false
    var currentFilename: String? = nil

    var fraction: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
}

extension GridViewModel {
    /// 批量导出。选择目录后，在后台逐张复制文件，主线程只更新进度。
    func batchExport() {
        guard exportTask == nil else { return }
        let photosToExport = selectedPhotosInVisible
        guard !photosToExport.isEmpty else { return }
        // 1) 弹目录选择 panel
        guard let destDir = runExportPanel() else { return }
        // 2) 后台异步复制，逐张更新进度
        exportProgress = ExportProgress(total: photosToExport.count)
        let photos = photosToExport
        exportTask = Task { @MainActor [weak self] in
            await self?.performExport(photos: photos, destDir: destDir)
        }
    }

    /// 取消当前导出。已开始复制的文件会完成，未开始的文件会停止。
    func cancelExport() {
        exportTask?.cancel()
        exportProgress?.isCancelling = true
    }

    /// 后台复制循环。主线程在每个 `await` 点让出，`copyItem` 在 detached
    /// 后台线程执行，所以大图库导出不会冻结窗口。
    private func performExport(photos: [Photo], destDir: URL) async {
        defer {
            exportProgress = nil
            exportTask = nil
        }
        var successCount = 0
        var failureCount = 0
        for (index, photo) in photos.enumerated() {
            guard !Task.isCancelled else { return }
            exportProgress?.current = index + 1
            exportProgress?.currentFilename = photo.filename
            do {
                try await Self.copyOne(
                    fileURL: photo.fileURL,
                    filename: photo.filename,
                    destDir: destDir
                )
                successCount += 1
                exportProgress?.successCount = successCount
            } catch is CancellationError {
                return
            } catch {
                failureCount += 1
                exportProgress?.failureCount = failureCount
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

    /// 在后台线程执行单张同步文件复制。`FileManager.copyItem` 是同步阻塞
    /// API，放在 `Task.detached` 里避免占用主线程。
    private nonisolated static func copyOne(
        fileURL: URL,
        filename: String,
        destDir: URL
    ) async throws {
        try await Task.detached(priority: .utility) { () throws -> Void in
            let destURL = destDir.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: destURL.path) {
                let unique = Self.uniqueDestinationForBatchExport(for: destURL)
                try FileManager.default.copyItem(at: fileURL, to: unique)
            } else {
                try FileManager.default.copyItem(at: fileURL, to: destURL)
            }
        }.value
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

    /// 避免导出时文件名冲突（纯函数，供后台复制调用）。
    nonisolated static func uniqueDestinationForBatchExport(for url: URL) -> URL {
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
