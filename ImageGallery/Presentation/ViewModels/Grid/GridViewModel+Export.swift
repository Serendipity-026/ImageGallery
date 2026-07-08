//
//  GridViewModel+Export.swift
//  ImageGallery
//
//  V6.139.4: 抽 批量导出 (batchExport + runExportPanel + executeExportCopy + uniqueDestinationForBatchExport) → GridViewModel+Export.swift
//    抽 1 段 (L15-L84, 70 行) — 批量导出业务
//    含: V6.67 (Q2 god method 拆分) batchExport 主体 + 2 helper (runExportPanel + executeExportCopy)
//      + 1 helper uniqueDestinationForBatchExport (V6.67 抽, 命名冲突解决)
//    V6.164 (C21 follow-up): executeExportCopy 失败 toast → core?.present(GalleryError.exportFailed(filename:)) 收口
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - GridViewModel (主 file + 跨 file extension) — 4 func 是 GridViewModel 成员
//    - selectedPhotosInVisible (GridViewModel) — 取选中 photo
//    - Copy.exportPanelTitle (i18n) — 导出 panel 标题
//    - GalleryError.exportFailed (主 file) — 失败 toast 收口
//    - NSOpenPanel (AppKit) — runExportPanel 调
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// 批量导出
    /// V6.67 (Q2 god method 拆分): 拆成 runExportPanel + executeExportCopy,
    ///   batchExport 主体从 33 行 → 11 行 (只有 wiring), 2 helper 各 10-15 行
    func batchExport() {
        let photosToExport = selectedPhotosInVisible
        guard !photosToExport.isEmpty else { return }
        // 1) 弹目录选择 panel
        guard let destDir = runExportPanel() else { return }
        // 2) copy 每张照片 + toast 汇总
        executeExportCopy(photos: photosToExport, destDir: destDir)
    }

    /// V6.67 (Q2): 弹 NSOpenPanel 让用户选导出目录
    /// - 返回 nil 表示用户取消
    /// - canChooseDirectories + canCreateDirectories: macOS 标准 export panel
    private func runExportPanel() -> URL? {
        let panel = NSOpenPanel()
        panel.title = Copy.exportPanelTitle
        panel.prompt = "导出"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// V6.67 (Q2): 实际 copy 文件到 destDir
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
                // V6.164 (C21 follow-up): 导出失败 toast 改 core?.present(GalleryError.exportFailed(filename:)) 收口
                //   行为等价: .transient → enqueueToast(Copy.exportFailed(filename), .error, .long, nil)
                //   V6.161 加了 Copy.exportFailed(_:) 但本 file V6.67 仍用硬编码 string — V6.164 顺手切到 i18n 真源
                //   0 视觉变化 (中文文案一致), 0 业务代码改动
                core?.present(GalleryError.exportFailed(filename: photo.filename))
            }
        }
        if successCount > 0 {
            enqueueToastHandler("已导出 \(successCount) 张图片", .success, .normal, nil)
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
