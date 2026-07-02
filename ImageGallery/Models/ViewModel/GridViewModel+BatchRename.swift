import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    // V6.164 (C21 follow-up): executeExportCopy 失败 toast → core?.present(GalleryError.exportFailed(filename:)) 收口
    // V6.165 (C21 收尾): batchRename 2 catch 块 (action + undo) 采集 firstError, 最后 present(GalleryError.batchRenameFailed) 1 次
    //   GalleryError.batchRenameFailed case 存在 0 caller 状态修复 (V6.161 创建后 0 caller)
    //   行为: errors > 0 时 1 个 partial-fail count toast + 1 个 GalleryError toast, partial 可定位具体原因
    //   1 个站点: L265 (V6.67 硬编码 string "导出失败：...") 切到 i18n 真源 + present(_:) 入口

    /// V5.12: 批量评分
    /// V6.35.3: 加 undo + coalesceId="rate" — 1s 内连续评分合并 (Photos.app 行为)
    func batchSetRating(_ rating: Int) {
        let photosToRate = selectedPhotosInVisible
        guard !photosToRate.isEmpty, let modelContext = core?.modelContext else { return }
        // V6.35.3: capture 原 rating — undo 还原用
        let originalRatings = photosToRate.map { $0.rating }
        BatchSetRatingMath.applyRating(rating, count: photosToRate.count) { index, r in
            photosToRate[index].rating = r
        }
        modelContext.saveWithLog { [weak self] _ in
            self?.enqueueToastHandler("批量评分失败", .error, .long, nil)
        }
        // V6.35.3: register undo (coalesceId="rate" — 1s 窗合并连续评分)
        let capturedPhotos = photosToRate
        let capturedOriginals = originalRatings
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            for (index, photo) in capturedPhotos.enumerated() where index < capturedOriginals.count {
                photo.rating = capturedOriginals[index]
            }
            if let modelContext = self.core?.modelContext {
                modelContext.saveWithLog { _ in }
            }
        }
        undoManager.registerUndoOnly(description: Copy.undoRate(rating), undo: undo, coalesceId: "rate")
    }

    /// V6.95.53 (V-8 P2): AppleScript "add tag" — 给当前选中的 photo 加一个 tag
    ///   跟 batchSetRating 同样 pattern: selectedPhotosInVisible + core.modelContext + saveWithLog
    ///   tag 不存在 → 先创建 (跟 Finder/Photos 真版范式一致)
    ///   失败: 无选中 / modelContext nil → return 0
    ///   返回: 加了 tag 的 photo 数
    @discardableResult
    func batchAddTag(_ name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }

        // 1) 查或建 tag (跟 existing tag 系统走 case-insensitive 匹配)
        let tag: Tag
        if let existing = allTags.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            tag = existing
        } else {
            tag = Tag(name: trimmed)
            modelContext.insert(tag)
            // 同步 allTags 缓存 (后续 .first(where:) 调用能查到)
            allTags.append(tag)
        }

        // 2) 给每张选中的 photo 加 tag (去重, 避免重复加)
        var addedCount = 0
        for photo in photos where !photo.tags.contains(where: { $0.id == tag.id }) {
            photo.tags.append(tag)
            addedCount += 1
        }

        if addedCount > 0 {
            modelContext.saveWithLog { [weak self] _ in
                self?.enqueueToastHandler("批量加 tag 失败", .error, .long, nil)
            }
            Logger.app.info("V6.95.53: batchAddTag \(trimmed, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }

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

    /// 在 visiblePhotos ∩ selectedIDs 上执行 trash 操作
    /// V5.13: 注入 onError
    /// V6.29.1: 不显示 toast, 由 caller 自己决定 (e.g. batchDelete 走 undo toast, permanentDeleteSelected 走普通 toast)
    ///   返回操作的照片数 (caller 用来生成 toast message / undo description)
    @discardableResult
    func performOnSelectedTrash(
        _ operation: (RecycleBinService, [Photo]) -> Void
    ) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 enqueueToastHandler
        //   旧 V6.95.0: 走 Copy.recycleBinOperationFailed(error.localizedDescription) 拼文案
        //   新: present(_:) 收口 1 行, .transient severity → enqueueToast, 走 GalleryError.userMessage
        //   operation 字符串 (e.g. "recycle" / "restore") 走 technicalDetail, 便于 log 定位
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
            }
        )
        operation(service, photos)
        let count = photos.count
        selection = .empty
        return count
    }

    /// 清空回收站
    func emptyTrash() {
        let trashed = allPhotos.filter { $0.isInTrash }
        guard !trashed.isEmpty, let modelContext = core?.modelContext else { return }
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 inline 文案
        //   旧 V6.95.0: inline "清空回收站失败：\(error.localizedDescription)" 拼文案 (丢 i18n)
        //   新: present(_:) 走 GalleryError.recycleBinFailed → Copy.recycleBinOperationFailed (i18n)
        //   operation: "purgeAll" 让 technicalDetail 包含具体操作, 便于 log 定位
        RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "purgeAll", underlying: error))
            }
        ).purgeAll(trashed)
        let count = trashed.count
        selection = .empty
        enqueueToastHandler("已清空回收站（\(count) 张）", .info, .normal, nil)
    }
}
