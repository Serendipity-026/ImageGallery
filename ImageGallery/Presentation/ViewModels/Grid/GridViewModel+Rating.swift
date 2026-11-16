//
//  GridViewModel+Rating.swift
//  ImageGallery
//
//  Batch rating operations for selected photos.
//

import Foundation
import SwiftUI
import SwiftData

extension GridViewModel {
    func batchToggleFavorite() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext() else { return }
        let shouldFavorite = !photos.allSatisfy(\.isFavorite)
        let previous = photos.map(\.isFavorite)
        let updated = Array(repeating: shouldFavorite, count: photos.count)

        func apply(_ values: [Bool]) -> Bool {
            for (photo, value) in zip(photos, values) { photo.isFavorite = value }
            guard context.saveWithLog(onError: { [weak self] error in
                self?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setFavorite, underlying: error)
                )
            }) else { return false }
            self.invalidatePhotoData()
            self.reconcileSelectionToVisiblePhotos()
            return true
        }

        guard apply(updated) else {
            for (photo, value) in zip(photos, previous) { photo.isFavorite = value }
            return
        }

        let description = shouldFavorite ? Copy.contextMenuFavorite : Copy.contextMenuUnfavorite
        undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: {
                guard apply(previous) else {
                    for (photo, value) in zip(photos, updated) { photo.isFavorite = value }
                    return false
                }
                return true
            },
            redo: {
                guard apply(updated) else {
                    for (photo, value) in zip(photos, previous) { photo.isFavorite = value }
                    return false
                }
                return true
            }
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.toastFavorite(photos.count, isFavorite: shouldFavorite),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.favorite"
        )
    }

    /// 批量评分完成后提供可恢复失败的撤销与重做。
    func batchSetRating(_ rating: Int) {
        let photosToRate = selectedPhotosInVisible
        guard !photosToRate.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let originalRatings = photosToRate.map { $0.rating }
        guard originalRatings.contains(where: { $0 != rating }) else { return }
        let updatedRatings = Array(repeating: rating, count: photosToRate.count)

        func apply(_ values: [Int]) -> Bool {
            for (photo, value) in zip(photosToRate, values) { photo.rating = value }
            guard modelContext.saveWithLog(onError: { [weak self] error in
                self?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setRating, underlying: error)
                )
            }) else { return false }
            self.invalidatePhotoData()
            self.reconcileSelectionToVisiblePhotos()
            return true
        }

        guard apply(updatedRatings) else {
            for (photo, value) in zip(photosToRate, originalRatings) { photo.rating = value }
            return
        }
        let description = Copy.undoRate(rating)
        undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: Set(photosToRate.map(\.id)),
            undo: {
                guard apply(originalRatings) else {
                    for (photo, value) in zip(photosToRate, updatedRatings) { photo.rating = value }
                    return false
                }
                return true
            },
            redo: {
                guard apply(updatedRatings) else {
                    for (photo, value) in zip(photosToRate, originalRatings) { photo.rating = value }
                    return false
                }
                return true
            },
            coalesceId: "rate"
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        // A single photo's rating is already visible in the grid and the
        // inspector, so a success toast would only add noise. Batch changes
        // stay toasted because the affected photos may be scrolled away.
        guard photosToRate.count > 1 else { return }
        dependencies.actions.enqueueToast(
            Copy.toastRated(photosToRate.count, rating: rating),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.rating"
        )
    }
}
