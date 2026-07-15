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
    /// - 执行步骤: 成功持久化后才注册 undo，单步撤销整批
    /// - 错误处理: 文件移动与 SwiftData 保存作为一个可补偿操作
    func batchRename(template: String) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // 规划步骤: 渲染 + 去重 + 收集 Plan
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return }
        // 执行步骤: 先完成可补偿操作，成功后再注册 undo。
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
    /// - 成功后走 undoManager.registerUndoOnlyResult，coalesceId="rename" 合并连续操作
    /// - 任一文件移动或 SwiftData 保存失败时，撤回已移动文件和内存修改
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) {
        let count = plans.count
        guard performRenameTransaction(plans: plans, modelContext: modelContext, direction: .forward) else {
            return
        }

        // Register only a completed, persisted operation. A failed save must
        // not add an undo item that refers to files which were rolled back.
        undoManager.registerUndoOnlyResult(
            description: Copy.undoBatchRename(count),
            undo: { [weak self] in
                self?.performRenameTransaction(plans: plans, modelContext: modelContext, direction: .undo) ?? false
            },
            redo: { [weak self] in
                self?.performRenameTransaction(plans: plans, modelContext: modelContext, direction: .forward) ?? false
            },
            coalesceId: "rename"
        )

        if collisionCount > 0 {
            enqueueToastHandler(Copy.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
        } else {
            enqueueToastHandler(Copy.toastBatchRenameSuccess(count), .success, .long, nil)
        }
    }

    private func performRenameTransaction(
        plans: [RenamePlan],
        modelContext: ModelContext,
        direction: RenameTransactionDirection
    ) -> Bool {
        let entries: [RenameFileTransaction.Entry]
        let recoveryEntries: [FileOperationRecoveryJournal.RenameEntry]
        let operation: PhotoMetadataOperation

        switch direction {
        case .forward:
            entries = plans.map { plan in
                let newURL = plan.oldURL.deletingLastPathComponent()
                    .appendingPathComponent("\(plan.newBase).\(plan.newExt)")
                return RenameFileTransaction.Entry(
                    sourceURL: plan.oldURL,
                    destinationURL: newURL,
                    apply: {
                        plan.photo.filename = "\(plan.newBase).\(plan.newExt)"
                        plan.photo.fileURL = newURL
                    },
                    revert: {
                        plan.photo.filename = plan.oldFilename
                        plan.photo.fileURL = plan.oldURL
                    }
                )
            }
            recoveryEntries = plans.map { plan in
                let destinationURL = plan.oldURL.deletingLastPathComponent()
                    .appendingPathComponent("\(plan.newBase).\(plan.newExt)")
                return FileOperationRecoveryJournal.RenameEntry(
                    photoID: plan.photo.id,
                    sourceURL: plan.oldURL,
                    destinationURL: destinationURL
                )
            }
            operation = .batchRename

        case .undo:
            entries = plans.reversed().map { plan in
                let newURL = plan.oldURL.deletingLastPathComponent()
                    .appendingPathComponent("\(plan.newBase).\(plan.newExt)")
                return RenameFileTransaction.Entry(
                    sourceURL: newURL,
                    destinationURL: plan.oldURL,
                    apply: {
                        plan.photo.filename = plan.oldFilename
                        plan.photo.fileURL = plan.oldURL
                    },
                    revert: {
                        plan.photo.filename = "\(plan.newBase).\(plan.newExt)"
                        plan.photo.fileURL = newURL
                    }
                )
            }
            recoveryEntries = plans.reversed().map { plan in
                let sourceURL = plan.oldURL.deletingLastPathComponent()
                    .appendingPathComponent("\(plan.newBase).\(plan.newExt)")
                return FileOperationRecoveryJournal.RenameEntry(
                    photoID: plan.photo.id,
                    sourceURL: sourceURL,
                    destinationURL: plan.oldURL
                )
            }
            operation = .batchRenameUndo
        }

        let recoveryJournal: FileOperationRecoveryJournal
        do {
            recoveryJournal = try FileOperationRecoveryJournal.rename(entries: recoveryEntries)
        } catch {
            Logger.imageIO.error("无法创建重命名恢复日志: \(error.localizedDescription, privacy: .public)")
            core?.present(GalleryError.batchRenameFailed(underlying: error))
            return false
        }

        let result = RenameFileTransaction.run(
            entries: entries,
            save: { try modelContext.save() }
        )
        invalidatePhotoData()

        switch result {
        case .success:
            try? recoveryJournal.complete()
            return true

        case .failure(let failure):
            Logger.imageIO.error(
                "batchRename transaction failed during \(failure.phase.rawValue, privacy: .public): \(failure.underlyingError.localizedDescription, privacy: .public)"
            )
            for rollbackError in failure.rollbackErrors {
                Logger.imageIO.fault(
                    "batchRename rollback failed: \(rollbackError.localizedDescription, privacy: .public)"
                )
            }

            if failure.phase == .save {
                NotificationCenter.default.post(
                    name: .photoMetadataUpdateFailed,
                    object: PhotoMetadataUpdateError(operation: operation, underlying: failure.underlyingError)
                )
            }
            if failure.phase == .fileMove || !failure.rollbackErrors.isEmpty {
                core?.present(
                    GalleryError.batchRenameFailed(
                        underlying: failure.rollbackErrors.first ?? failure.underlyingError
                    )
                )
            }
            if failure.rollbackErrors.isEmpty {
                try? recoveryJournal.complete()
            }
            return false
        }
    }

    private enum RenameTransactionDirection {
        case forward
        case undo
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

/// Performs a file rename together with a model save, and restores every
/// completed file move when either phase fails. Kept independent from SwiftData
/// so the failure path can be tested deterministically.
@MainActor
struct RenameFileTransaction {
    struct Entry {
        let sourceURL: URL
        let destinationURL: URL
        let apply: () -> Void
        let revert: () -> Void
    }

    enum Phase: String, Equatable {
        case fileMove
        case save
    }

    struct Failure: Error {
        let phase: Phase
        let underlyingError: Error
        let rollbackErrors: [Error]
    }

    static func run(
        entries: [Entry],
        save: () throws -> Void,
        move: (URL, URL) throws -> Void = { sourceURL, destinationURL in
            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
        }
    ) -> Result<Void, Failure> {
        var completedEntries: [Entry] = []

        for entry in entries {
            do {
                try move(entry.sourceURL, entry.destinationURL)
                entry.apply()
                completedEntries.append(entry)
            } catch {
                return .failure(
                    Failure(
                        phase: .fileMove,
                        underlyingError: error,
                        rollbackErrors: restore(completedEntries, move: move)
                    )
                )
            }
        }

        do {
            try save()
            return .success(())
        } catch {
            return .failure(
                Failure(
                    phase: .save,
                    underlyingError: error,
                    rollbackErrors: restore(completedEntries, move: move)
                )
            )
        }
    }

    private static func restore(
        _ entries: [Entry],
        move: (URL, URL) throws -> Void
    ) -> [Error] {
        var errors: [Error] = []
        for entry in entries.reversed() {
            do {
                try move(entry.destinationURL, entry.sourceURL)
                entry.revert()
            } catch {
                errors.append(error)
                // The file is still at destination. Keep this entry's model
                // in the destination state so SwiftData matches the disk,
                // without rolling back unrelated edits in the shared context.
                entry.apply()
            }
        }
        return errors
    }
}
