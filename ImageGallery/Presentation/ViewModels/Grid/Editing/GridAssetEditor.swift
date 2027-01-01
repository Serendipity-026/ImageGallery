//
//  GridAssetEditor.swift
//  ImageGallery
//
//  File-level edits on selected photos: single rename, batch rename planning
//  and execution, and rotation dispatch. Transaction and recovery semantics
//  live here so the grid model stays a coordinator. Reach it via
//  `grid.assetEditor`.
//

import Foundation
import os
import SwiftData
import SwiftUI

@MainActor
struct GridAssetEditor {
    let grid: GridViewModel

    // MARK: - Single rename

    @discardableResult
    func renamePhoto(_ photo: Photo, baseName: String) -> Bool {
        let name = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard BatchRenameTemplate.isSafeFilenameComponent(name),
              let context = grid.dependencies.state.library.modelContext(),
              photo.modelContext === context else { return false }
        let oldURL = photo.fileURL
        if name == oldURL.deletingPathExtension().lastPathComponent { return true }
        let destination = oldURL.deletingLastPathComponent().appendingPathComponent(name)
            .appendingPathExtension(oldURL.pathExtension)
        guard !FileManager.default.fileExists(atPath: destination.path) else { return false }
        let plan = RenamePlan(photo: photo, oldURL: oldURL, oldFilename: photo.filename,
                              newBase: name, newExt: oldURL.pathExtension)
        return executeRenamePlans(plans: [plan], collisionCount: 0, modelContext: context)
    }

    // MARK: - Batch rename

    /// Template: {n} {n:N} {originalName} (see BatchRenameTemplate)
    /// - Planning: render in prepareRenamePlans and deduplicate (within-batch + on-disk)
    /// - Execution: register a single-step batch undo only after persistence succeeds
    /// - Errors: file moves and the SwiftData save form one compensable operation
    @discardableResult
    func batchRename(template: String) -> Bool {
        batchRename(photos: grid.selectedPhotosInVisible, template: template)
    }

    /// Explicit targets for an already-open editor; selection can change in
    /// another surface without changing this transaction's subject.
    @discardableResult
    func batchRename(photos: [Photo], template: String) -> Bool {
        guard !photos.isEmpty, let modelContext = grid.dependencies.state.library.modelContext(),
              photos.allSatisfy({ $0.modelContext === modelContext }) else { return false }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        // Planning step: render, deduplicate, and collect plans.
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return false }
        // Execution step: run the compensable operation first, then register undo on success.
        return executeRenamePlans(plans: result.plans, collisionCount: result.collisionCount, modelContext: modelContext)
    }

    /// Batch rename planning step.
    /// - Renders the template, uniquifies within the batch, and checks collisions on disk
    /// - Exhausting _1.._9999 increments collisionCount and skips that photo (others still rename)
    /// - Returns nil when no executable plan remains (empty selection or every template failed)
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
                // Other BatchRenameError cases (unexpected internal errors) skip this photo too.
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

    /// Batch rename execution step.
    /// - On success registers undo via undoManager.registerUndoOnlyResult, coalesceId="rename"
    /// - Any file move or SwiftData save failure rolls back moved files and in-memory edits
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) -> Bool {
        let count = plans.count
        guard Self.performRenameTransaction(
            plans: plans, modelContext: modelContext, direction: .forward, on: grid
        ) else {
            return false
        }

        // Register only a completed, persisted operation. A failed save must
        // not add an undo item that refers to files which were rolled back.
        grid.undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoBatchRename(count),
            affectedPhotoIDs: Set(plans.map { $0.photo.id }),
            undo: { [weak grid] in
                guard let grid else { return false }
                return Self.performRenameTransaction(
                    plans: plans, modelContext: modelContext, direction: .undo, on: grid
                )
            },
            redo: { [weak grid] in
                guard let grid else { return false }
                return Self.performRenameTransaction(
                    plans: plans, modelContext: modelContext, direction: .forward, on: grid
                )
            },
            coalesceId: "rename"
        )

        if collisionCount > 0 {
            grid.dependencies.actions.enqueueToast(Copy.Batch.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
        } else {
            grid.dependencies.actions.enqueueToast(Copy.Batch.toastBatchRenameSuccess(count), .success, .long, nil)
        }
        return true
    }

    private static func performRenameTransaction(
        plans: [RenamePlan],
        modelContext: ModelContext,
        direction: RenameTransactionDirection,
        on grid: GridViewModel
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
            grid.dependencies.actions.presentError(GalleryError.batchRenameFailed(underlying: error))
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
        grid.invalidatePhotoData()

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
                grid.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(
                        operation: operation,
                        underlying: failure.underlyingError
                    )
                )
            }
            if failure.phase == .fileMove || !failure.rollbackErrors.isEmpty {
                grid.dependencies.actions.presentError(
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

    private static func completeRecoveryJournal(_ journal: FileOperationRecoveryJournal) {
        do {
            try journal.complete()
        } catch {
            Logger.imageIO.error(
                "重命名恢复日志清理失败: \(error.localizedDescription, privacy: .private)"
            )
        }
    }

    // MARK: - Rotation

    /// Freeze this command's targets; file work and result-aware history are
    /// owned by the window's coordinator, shared by every rotation entry point.
    func rotateSelected(clockwise: Bool) {
        // Video, audio, and documents have no pixels; selecting only those is
        // not a rotation request, and a mixed selection rotates the images.
        let ids = grid.selectedPhotosInVisible
            .filter { LibraryMediaKind.candidate(for: $0.fileURL) == .image }
            .map(\.id)
        guard !ids.isEmpty else {
            grid.dependencies.actions.enqueueToast(Copy.Library.toastSelectRotateFirst, .info, .normal, nil)
            return
        }
        guard let context = grid.dependencies.state.library.modelContext(),
              let storage = grid.dependencies.services.photoStorage else { return }
        if ids.count >= 10 {
            grid.dependencies.actions.enqueueToast(Copy.Library.toastRotatingProgress(ids.count), .info, .short, nil)
        }
        grid.rotationCoordinator.enqueue(
            photoIDs: ids, clockwise: clockwise, context: context, undoManager: grid.undoManager,
            storage: storage,
            didCommit: { [weak grid] ids in
                grid?.refreshThumbnails(for: ids)
                grid?.invalidatePhotoData()
            },
            didFinish: { [weak grid] outcome in
                guard let grid else { return }
                let succeeded = outcome.rotatedCount
                let failed = outcome.requestedCount - succeeded
                let undo = succeeded > 0 ? grid.undoManager.undoActionForCurrentEntry() : nil
                grid.dependencies.actions.enqueueToast(
                    failed == 0 ? Copy.Library.toastRotated(succeeded) : Copy.Library.toastRotationIncomplete(succeeded, failed: failed),
                    failed == 0 ? .success : .warning,
                    failed == 0 ? .normal : .long,
                    undo
                )
            },
            didFailVersionSwitch: { [weak grid] in
                grid?.dependencies.actions.enqueueToast(Copy.Library.toastRotationHistoryFailed, .warning, .long, nil)
            }
        )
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

extension GridViewModel {
    /// File edits bound to this grid model (rename, batch rename, rotation).
    var assetEditor: GridAssetEditor { GridAssetEditor(grid: self) }
}
