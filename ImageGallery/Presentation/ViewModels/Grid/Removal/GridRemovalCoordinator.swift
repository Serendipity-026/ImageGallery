//
//  GridRemovalCoordinator.swift
//  ImageGallery
//
//  Recycle-bin and permanent-deletion flows for the grid selection: move to
//  trash, restore, empty trash, duplicate cleanup and permanent purge. Each
//  step keeps the undo entry and in-flight guards with the transaction that
//  produced it. Reach it through `grid.removalCoordinator`.
//

import Foundation
import SwiftData
import SwiftUI
import os

@MainActor
struct GridRemovalCoordinator {
    let grid: GridViewModel

    // MARK: - Trash operations

    /// Applies a trash operation to visiblePhotos ∩ selectedIDs and returns the handled count for feedback.
    func performOnSelectedTrash(
        _ operation: (RecycleBinService, [Photo]) -> Bool
    ) -> Int {
        let photos = grid.selectedPhotosInVisible
        guard !photos.isEmpty,
              let service = grid.dependencies.services.recycleBinService(operation: .recycle) else { return 0 }
        // Operation string feeds GalleryError technical detail for diagnostics.
        guard operation(service, photos) else {
            grid.invalidatePhotoData()
            return 0
        }
        let count = photos.count
        grid.selection = .empty
        grid.invalidatePhotoData()
        return count
    }

    /// Empties Recently Deleted.
    func emptyTrash() async {
        let trashed = grid.allPhotos.filter { $0.isInTrash }
        await startPermanentDeletion(trashed, operation: .purgeAll, successMessage: { result in
            result.cleanupErrors.isEmpty
                ? Copy.Action.recycledBinEmptied(result.deletedCount)
                : Copy.Action.recordsDeletedPendingCleanup(result.deletedCount)
        })
    }

    /// Restores the selected photos from Recently Deleted.
    func restoreSelectedFromTrash() {
        let photos = grid.selectedPhotosInVisible.filter { $0.isInTrash }
        guard !photos.isEmpty,
              let service = grid.dependencies.services.recycleBinService(operation: .restore) else { return }
        guard service.restore(photos) else {
            grid.invalidatePhotoData()
            return
        }
        let count = photos.count
        grid.selection = .empty
        grid.invalidatePhotoData()
        let restoredPhotos = photos
        let undo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(restoredPhotos)
            grid.invalidatePhotoData()
            return recycled
        }
        let redo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(restoredPhotos)
            grid.invalidatePhotoData()
            return restored
        }
        grid.undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoRestore(count),
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: undo,
            redo: redo
        )
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Action.restoredShort(count),
            .success,
            .normal,
            undoAction
        )
    }

    /// Permanently deletes the selected photos from Recently Deleted.
    func permanentDeleteSelected() async {
        let photos = grid.selectedPhotosInVisible.filter { $0.isInTrash }
        await startPermanentDeletion(photos, operation: .purge, successMessage: { result in
            result.cleanupErrors.isEmpty
                ? Copy.Action.permanentlyDeleted(result.deletedCount)
                : Copy.Action.recordsDeletedPendingCleanup(result.deletedCount)
        })
    }

    func requestPermanentDeleteSelected() {
        guard grid.selectedPhotosInVisible.contains(where: \.isInTrash) else { return }
        grid.showingPermanentDeleteConfirm = true
    }

    /// Keeps the newest copy in each duplicate group and moves the rest to Recently Deleted.
    func keepNewestPerDuplicateGroup() {
        let keeping = Dictionary(uniqueKeysWithValues: grid.duplicateGroups.compactMap { group -> (String, UUID)? in
            guard let newest = group.max(by: { $0.importedAt < $1.importedAt }),
                  let hash = newest.fileHash else { return nil }
            return (hash, newest.id)
        })
        Task { @MainActor [weak grid] in
            _ = await grid?.removalCoordinator.cleanDuplicateGroups(keeping: keeping)
        }
    }

    /// Merges useful metadata into the chosen keeper for each duplicate group,
    /// then moves the remaining copies to Recently Deleted in one transaction.
    @discardableResult
    func cleanDuplicateGroups(keeping keeperByHash: [String: UUID]) async -> DuplicateCleanupService.Result? {
        guard !grid.duplicateCleanupInFlight,
              let container = grid.dependencies.state.library.modelContext()?.container else { return nil }
        grid.duplicateCleanupInFlight = true
        defer { grid.duplicateCleanupInFlight = false }
        do {
            let result = try await DuplicateCleanupService.clean(keeping: keeperByHash, in: container)
            grid.selection = .empty
            grid.refreshRelationSnapshots()
            grid.invalidatePhotoData()
            grid.dependencies.actions.enqueueToast(
                Copy.Library.duplicateCleanupComplete(result.recycledCount, merged: result.mergedFieldCount),
                .success,
                .normal,
                nil
            )
            return result
        } catch is CancellationError {
            grid.invalidatePhotoData()
            return nil
        } catch {
            grid.dependencies.actions.presentError(GalleryError.recycleBinFailed(operation: .duplicateCleanup, underlying: error))
            grid.invalidatePhotoData()
            return nil
        }
    }

    private func startPermanentDeletion(
        _ photos: [Photo],
        operation: RecycleBinOperation,
        successMessage: @escaping (PermanentDeletionTransaction.Success) -> String
    ) async {
        let photoIDs = Set(photos.map(\.id))
        guard !photos.isEmpty,
              grid.permanentDeletionInFlightIDs.isDisjoint(with: photoIDs),
              let service = grid.dependencies.services.recycleBinService(operation: operation) else { return }
        grid.permanentDeletionInFlightIDs.formUnion(photoIDs)

        defer { grid.permanentDeletionInFlightIDs.subtract(photoIDs) }
        guard let result = await service.purgeAll(photos) else {
            grid.invalidatePhotoData()
            return
        }
        // The synchronous purge publication removed only affected selection.
        // Do not clear a new user selection made during async file cleanup.
        grid.invalidatePhotoData()
        grid.dependencies.actions.enqueueToast(
            successMessage(result),
            result.cleanupErrors.isEmpty ? .info : .warning,
            .normal,
            nil
        )
    }

    // MARK: - Batch and single deletion

    /// Clears the selection when the sidebar section changes.
    func clearSelectionOnFilterChange() {
        if !grid.selection.isEmpty {
            grid.selection = .empty
        }
    }

    /// Deletes one photo by moving it to Recently Deleted and registering restore undo.
    func deleteSinglePhoto() {
        guard let photo = grid.singleSelectedPhoto else { return }
        let count = performOnSelectedTrash({ svc, photos in svc.recycle(photos[0]) })
        guard count > 0 else { return }
        let capturedPhoto = photo
        let undo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(capturedPhoto)
            grid.invalidatePhotoData()
            return restored
        }
        let redo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(capturedPhoto)
            grid.invalidatePhotoData()
            return recycled
        }
        // Toast and ⌘Z must consume the entry through the same manager to keep redo state consistent.
        grid.undoManager.registerUndoOnlyResult(description: Copy.Batch.undoDeleteOne, affectedPhotoIDs: [photo.id], undo: undo, redo: redo)
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Action.movedToRecycleBin(retentionDays: grid.settings.trashRetentionDays),
            .info,
            .normal,
            undoAction
        )
    }

    /// Batch delete by moving the selection to Recently Deleted with a batch-restore undo entry.
    func batchDelete() {
        // Capture photos up front (performOnSelectedTrash clears the selection).
        let photos = grid.selectedPhotosInVisible
        guard !photos.isEmpty else { return }
        let count = performOnSelectedTrash({ svc, photos in svc.recycle(photos) })
        guard count > 0 else { return }
        let capturedPhotos = photos
        let undo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(capturedPhotos)
            grid.invalidatePhotoData()
            if restored {
                grid.dependencies.actions.enqueueToast(Copy.Batch.toastRestored(capturedPhotos.count), .success, .normal, nil)
            }
            return restored
        }
        let redo: () -> Bool = { [weak grid] in
            guard let grid,
                  let service = grid.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(capturedPhotos)
            grid.invalidatePhotoData()
            return recycled
        }
        // Toast and ⌘Z must consume the entry through the same manager to keep redo state consistent.
        grid.undoManager.registerUndoOnlyResult(description: Copy.Batch.undoDeleteMany(count), affectedPhotoIDs: Set(photos.map(\.id)), undo: undo, redo: redo)
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastMovedToRecycleBinCount(count),
            .info,
            .normal,
            undoAction
        )
    }
}

extension GridViewModel {
    /// Recycle-bin and permanent deletion flows bound to this grid model.
    var removalCoordinator: GridRemovalCoordinator { GridRemovalCoordinator(grid: self) }
}
