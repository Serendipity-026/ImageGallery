//
//  GridViewModel+Rating.swift
//  ImageGallery
//
//  Batch rating operations for selected photos.
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    func batchToggleFavorite() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext() else { return }
        let shouldFavorite = !photos.allSatisfy(\.isFavorite)
        let previous = photos.map(\.isFavorite)
        for photo in photos { photo.isFavorite = shouldFavorite }
        guard context.saveWithLog() else {
            for (photo, value) in zip(photos, previous) { photo.isFavorite = value }
            return
        }
        invalidatePhotoData()
    }

    /// 批量评分，连续评分操作按 `rate` coalesce id 合并 undo。
    func batchSetRating(_ rating: Int) {
        let photosToRate = selectedPhotosInVisible
        guard !photosToRate.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        // Capture original ratings for undo.
        let originalRatings = photosToRate.map { $0.rating }
        BatchSetRatingMath.applyRating(rating, count: photosToRate.count) { index, r in
            photosToRate[index].rating = r
        }
        invalidatePhotoData()
        modelContext.saveWithLog(onError: { [weak self] error in
            self?.dependencies.actions.presentError(GalleryError.photoMetadataUpdateFailed(operation: .setRating, underlying: error))
        })
        let capturedPhotos = photosToRate
        let capturedOriginals = originalRatings
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            for (index, photo) in capturedPhotos.enumerated() where index < capturedOriginals.count {
                photo.rating = capturedOriginals[index]
            }
            self.invalidatePhotoData()
            if let modelContext = self.dependencies.state.library.modelContext() {
                modelContext.saveWithLog(onError: { [weak self] error in
                    self?.dependencies.actions.presentError(GalleryError.photoMetadataUpdateFailed(operation: .setRating, underlying: error))
                })
            }
        }
        let description = Copy.undoRate(rating)
        undoManager.registerUndoOnly(description: description, undo: undo, coalesceId: "rate")
        guard photosToRate.count > 1 else { return }
        let manager = undoManager
        dependencies.actions.enqueueToast(
            description,
            .success,
            .normal,
            { [weak manager] in manager?.undo() },
            coalescingKey: "batch.rating"
        )
    }
}
