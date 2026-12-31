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
    @discardableResult
    func renamePhoto(_ photo: Photo, baseName: String) -> Bool {
        let name = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard BatchRenameTemplate.isSafeFilenameComponent(name),
              let context = dependencies.state.library.modelContext(), photo.modelContext === context else { return false }
        let oldURL = photo.fileURL
        if name == oldURL.deletingPathExtension().lastPathComponent { return true }
        let destination = oldURL.deletingLastPathComponent().appendingPathComponent(name)
            .appendingPathExtension(oldURL.pathExtension)
        guard !FileManager.default.fileExists(atPath: destination.path) else { return false }
        let plan = RenamePlan(photo: photo, oldURL: oldURL, oldFilename: photo.filename,
                              newBase: name, newExt: oldURL.pathExtension)
        return executeRenamePlans(plans: [plan], collisionCount: 0, modelContext: context)
    }

    // MARK: - 批量重命名
    /// 模板: {n} {n:N} {originalName} (见 BatchRenameTemplate)
    /// - 规划步骤: prepareRenamePlans 渲染 + 去重 (within-batch + on-disk 双层)
    /// - 执行步骤: 成功持久化后才注册 undo，单步撤销整批
    /// - 错误处理: 文件移动与 SwiftData 保存作为一个可补偿操作
    @discardableResult
    func batchRename(template: String) -> Bool {
        batchRename(photos: selectedPhotosInVisible, template: template)
    }

    /// Explicit targets for an already-open editor; selection can change in
    /// another surface without changing this transaction's subject.
    @discardableResult
    func batchRename(photos: [Photo], template: String) -> Bool {
        guard !photos.isEmpty, let modelContext = dependencies.state.library.modelContext(),
              photos.allSatisfy({ $0.modelContext === modelContext }) else { return false }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        // 规划步骤: 渲染 + 去重 + 收集 Plan
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return false }
        // 执行步骤: 先完成可补偿操作，成功后再注册 undo。
        return executeRenamePlans(plans: result.plans, collisionCount: result.collisionCount, modelContext: modelContext)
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
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) -> Bool {
        let count = plans.count
        guard performRenameTransaction(plans: plans, modelContext: modelContext, direction: .forward) else {
            return false
        }

        // Register only a completed, persisted operation. A failed save must
        // not add an undo item that refers to files which were rolled back.
        undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoBatchRename(count),
            affectedPhotoIDs: Set(plans.map { $0.photo.id }),
            undo: { [weak self] in
                self?.performRenameTransaction(plans: plans, modelContext: modelContext, direction: .undo) ?? false
            },
            redo: { [weak self] in
                self?.performRenameTransaction(plans: plans, modelContext: modelContext, direction: .forward) ?? false
            },
            coalesceId: "rename"
        )

        if collisionCount > 0 {
            dependencies.actions.enqueueToast(Copy.Batch.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
        } else {
            dependencies.actions.enqueueToast(Copy.Batch.toastBatchRenameSuccess(count), .success, .long, nil)
        }
        return true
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
            Logger.imageIO.error("无法创建重命名恢复日志: \(error.localizedDescription, privacy: .private)")
            dependencies.actions.presentError(GalleryError.batchRenameFailed(underlying: error))
            return false
        }

        let result = RenameFileTransaction.run(
            entries: entries,
            save: {
                // Keep autosave out of this compensating transaction. A failed
                // save must not leave reverted values in a hasChanges state for
                // a later, unrelated save to commit.
                let wasAutosaveEnabled = modelContext.autosaveEnabled
                modelContext.autosaveEnabled = false
                defer { modelContext.autosaveEnabled = wasAutosaveEnabled }
                do {
                    try modelContext.save()
                } catch {
                    modelContext.rollback()
                    throw error
                }
            }
        )
        invalidatePhotoData()

        switch result {
        case .success:
            completeRecoveryJournal(recoveryJournal)
            return true

        case .failure(let failure):
            Logger.imageIO.error(
                "batchRename transaction failed during \(failure.phase.rawValue, privacy: .public): \(failure.underlyingError.localizedDescription, privacy: .private)"
            )
            for rollbackError in failure.rollbackErrors {
                Logger.imageIO.fault(
                    "batchRename rollback failed: \(rollbackError.localizedDescription, privacy: .private)"
                )
            }

            if failure.phase == .save {
                dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(
                        operation: operation,
                        underlying: failure.underlyingError
                    )
                )
            }
            if failure.phase == .fileMove || !failure.rollbackErrors.isEmpty {
                dependencies.actions.presentError(
                    GalleryError.batchRenameFailed(
                        underlying: failure.rollbackErrors.first ?? failure.underlyingError
                    )
                )
            }
            if failure.rollbackErrors.isEmpty {
                completeRecoveryJournal(recoveryJournal)
            }
            return false
        }
    }

    private func completeRecoveryJournal(_ journal: FileOperationRecoveryJournal) {
        do {
            try journal.complete()
        } catch {
            Logger.imageIO.error(
                "重命名恢复日志清理失败: \(error.localizedDescription, privacy: .private)"
            )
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
