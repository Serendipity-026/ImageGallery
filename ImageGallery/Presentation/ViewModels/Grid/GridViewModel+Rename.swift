//
//  GridViewModel+Rename.swift
//  ImageGallery
//
//  Batch rename planning, execution, undo, and collision handling.
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    // MARK: - 批量重命名
    /// 模板: {n} {n:N} {originalName} (见 BatchRenameTemplate)
    /// - 规划步骤: prepareRenamePlans 渲染 + 去重 (within-batch + on-disk 双层)
    /// - 执行步骤: executeRenamePlans 走 undoManager.registerAction, 单步撤销整批
    /// - 错误处理: per-photo try, 失败计数, 单次 toast 汇总
    func batchRename(template: String) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // 规划步骤: 渲染 + 去重 + 收集 Plan
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return }
        // 执行步骤: 注册 undoManager action + 弹 toast
        executeRenamePlans(plans: result.plans, collisionCount: result.collisionCount, modelContext: modelContext)
    }

    /// 批量重命名规划步骤。
    /// - 渲染 template + within-batch uniquify + on-disk collision check
    /// - 撞名 _1.._9999 耗尽 → collisionCount++, 跳过这条 (其他 photo 仍 rename)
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
            // If _1.._9999 are all exhausted, skip this photo and report a collision.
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

    /// 批量重命名执行步骤。
    /// - 走 undoManager.registerAction, coalesceId="rename" 合并连续操作
    /// - per-photo try, 失败计数, 单次 toast 汇总
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) {
        let count = plans.count
        // Coalesce rapid consecutive renames into one undo step.
        undoManager.registerAction(
            description: Copy.undoBatchRename(count),
            action: { [weak self] in
                var errors = 0
                // Keep the first error for a single final presentation.
                var firstError: Error?
                for p in plans {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: p.oldURL, to: newURL)
                        p.photo.filename = "\(p.newBase).\(p.newExt)"
                        p.photo.fileURL = newURL
                    } catch {
                        Logger.imageIO.error("batchRename 失败: \(p.oldURL.lastPathComponent, privacy: .public) → \(newURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstError == nil { firstError = error }
                        errors += 1
                    }
                }
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .batchRename, underlying: error)
                    )
                }
                // Report collision exhaustion separately from file-system rename failures.
                if collisionCount > 0 {
                    self?.enqueueToastHandler(Copy.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
                }
                if errors > 0 {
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
                // Keep the first undo error for a single final presentation.
                var firstUndoError: Error?
                for p in plans.reversed() {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: newURL, to: p.oldURL)
                        p.photo.filename = p.oldFilename
                        p.photo.fileURL = p.oldURL
                    } catch {
                        Logger.imageIO.error("batchRename undo 失败: \(newURL.lastPathComponent, privacy: .public) → \(p.oldURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstUndoError == nil { firstUndoError = error }
                        undoErrors += 1
                    }
                }
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .batchRenameUndo, underlying: error)
                    )
                }
                if undoErrors > 0 {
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

    /// Rename plan shared by planning, execution, and undo helpers.
    private struct RenamePlan {
        let photo: Photo
        let oldURL: URL
        let oldFilename: String
        let newBase: String
        let newExt: String
    }
}
