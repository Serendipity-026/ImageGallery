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
    // MARK: - P4.2: 批量重命名
    /// 模板: {n} {n:N} {originalName} (见 BatchRenameTemplate)
    /// - 规划阶段: prepareRenamePlans 渲染 + 去重 (within-batch + on-disk 双层)
    /// - 执行阶段: executeRenamePlans 走 undoManager.registerAction, 单步撤销整批
    /// - 错误处理: per-photo try, 失败计数, 单次 toast 汇总 (V6.08 教训: 不静默)
    /// V6.67 (Q2 god method 拆分): 拆成 prepareRenamePlans + executeRenamePlans,
    ///   batchRename 主体从 125 行 → 22 行 (只有 wiring), 2 helper 各 30-50 行
    func batchRename(template: String) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // 规划阶段: 渲染 + 去重 + 收集 Plan
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return }
        // 执行阶段: 注册 undoManager action + 弹 toast
        executeRenamePlans(plans: result.plans, collisionCount: result.collisionCount, modelContext: modelContext)
    }

    /// V6.67 (Q2): 批量重命名 — 规划阶段
    /// - 渲染 template + within-batch uniquify + on-disk collision check
    /// - V6.58 (audit P1.4): 撞名 _1.._9999 耗尽 → collisionCount++, 跳过这条 (其他 photo 仍 rename)
    /// - 返回 nil 表示没有可执行 plan (空 selection 或 template 全 fail)
    private func prepareRenamePlans(template: String, photos: [Photo]) -> (plans: [RenamePlan], collisionCount: Int)? {
        var collisionCount = 0
        var plans: [RenamePlan] = []
        var reserved = Set<String>()

        for (i, photo) in photos.enumerated() {
            let oldURL = photo.fileURL
            let oldFilename = photo.filename
            let ext = oldURL.pathExtension
            let originalBase = oldURL.deletingPathExtension().lastPathComponent

            // 1) render
            guard let rendered = try? BatchRenameTemplate.render(
                template: template, index: i + 1, totalCount: photos.count,
                originalFilename: originalBase
            ) else { continue }

            // 2) skip self-rename (template produces same name as original)
            if rendered == originalBase && ext == oldURL.pathExtension {
                reserved.insert("\(rendered).\(ext)")
                continue
            }

            // 3) uniquify (within-batch + on-disk)
            // V6.58 (audit P1.4): uniquify 现在 throws tooManyCollisions (极端 adversarial case)
            //   撞名 _1.._9999 都耗尽 → 跳过这条 (其他 photo 仍 rename), 弹 toast 告知用户
            let uniquifyResult: (baseName: String, ext: String)
            do {
                uniquifyResult = try BatchRenameTemplate.uniquify(
                    baseName: rendered, ext: ext, existingReserved: reserved,
                    onDiskCheck: { name in
                        let candidateURL = oldURL.deletingLastPathComponent()
                            .appendingPathComponent(name)
                        return FileManager.default.fileExists(atPath: candidateURL.path)
                    }
                )
            } catch BatchRenameTemplate.BatchRenameError.tooManyCollisions {
                collisionCount += 1
                continue
            } catch {
                // 其他 BatchRenameError (例如 unexpected 内部错误) — 跳过这条
                collisionCount += 1
                continue
            }
            let (finalBase, finalExt) = uniquifyResult
            reserved.insert("\(finalBase).\(finalExt)")
            plans.append(RenamePlan(
                photo: photo, oldURL: oldURL, oldFilename: oldFilename,
                newBase: finalBase, newExt: finalExt
            ))
        }
        guard !plans.isEmpty else { return nil }
        return (plans, collisionCount)
    }

    /// V6.67 (Q2): 批量重命名 — 执行阶段
    /// - 走 undoManager.registerAction, coalesceId="rename" 合并连续操作
    /// - per-photo try, 失败计数, 单次 toast 汇总
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) {
        let count = plans.count
        // V6.36.3: coalesceId="rename" — 1s 内连续 batchRename 合并
        //   用 labeled closure 参数 (action/undo 显式 label) — coalesceId 必须在末位
        //   trailing closure 语法只能用在最后一个 closure 参数, 多个 closure 必须 labeled
        undoManager.registerAction(
            description: Copy.undoBatchRename(count),
            action: { [weak self] in
                var errors = 0
                // V6.165: 采集第一个 catch error, 最后 present 1 次 (避免 per-photo toast 爆斗)
                var firstError: Error?
                for p in plans {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: p.oldURL, to: newURL)
                        p.photo.filename = "\(p.newBase).\(p.newExt)"
                        p.photo.fileURL = newURL
                    } catch {
                        // V6.165 (C21 收尾): 采集 firstError, 本地文件到 copy 报错后, errors += 1
                        //   最后 present(GalleryError.batchRenameFailed(underlying: firstError)) 1 次, 又保留 partial-fail count toast
                        Logger.imageIO.error("batchRename 失败: \(p.oldURL.lastPathComponent, privacy: .public) → \(newURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstError == nil { firstError = error }
                        errors += 1
                    }
                }
                modelContext.saveWithLog()
                // V6.58 (audit P1.4): 报告 collisionCount (极端撞名 _1.._9999 耗尽)
                //   加在 errors 之前, 区分 "重命名失败" vs "找不到 unique 名字"
                if collisionCount > 0 {
                    self?.enqueueToastHandler(Copy.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
                }
                if errors > 0 {
                    // V6.165: 汇总 toast (走 Copy.toastBatchRenamePartialFail) + 首个 error present 1 次
                    self?.enqueueToastHandler(Copy.toastBatchRenamePartialFail(errors), .error, .long, nil)
                    if let firstError {
                        self?.core?.present(GalleryError.batchRenameFailed(underlying: firstError))
                    }
                } else if collisionCount == 0 {
                    self?.enqueueToastHandler(Copy.toastBatchRenameSuccess(count), .success, .long, nil)
                }
                _ = self
            },
            undo: { [weak self] in
                var undoErrors = 0
                // V6.165: undo 采集第一个 catch error, 最后 present 1 次
                var firstUndoError: Error?
                for p in plans.reversed() {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: newURL, to: p.oldURL)
                        p.photo.filename = p.oldFilename
                        p.photo.fileURL = p.oldURL
                    } catch {
                        // V6.165: 采集 firstUndoError, 最后 present 1 次
                        Logger.imageIO.error("batchRename undo 失败: \(newURL.lastPathComponent, privacy: .public) → \(p.oldURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstUndoError == nil { firstUndoError = error }
                        undoErrors += 1
                    }
                }
                modelContext.saveWithLog()
                if undoErrors > 0 {
                    // V6.165: 汇总 toast (走 Copy.toastBatchRenameUndoPartialFail) + 首个 error present 1 次
                    self?.enqueueToastHandler(Copy.toastBatchRenameUndoPartialFail(undoErrors), .error, .long, nil)
                    if let firstUndoError {
                        self?.core?.present(GalleryError.batchRenameFailed(underlying: firstUndoError))
                    }
                }
                _ = self
            },
            coalesceId: "rename"
        )
    }

    /// V6.67 (Q2): RenamePlan — 改名方案 (extracted from local struct in batchRename V6.58)
    /// 提到 file-scope 让 helper method 也能用
    private struct RenamePlan {
        let photo: Photo
        let oldURL: URL
        let oldFilename: String
        let newBase: String
        let newExt: String
    }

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
