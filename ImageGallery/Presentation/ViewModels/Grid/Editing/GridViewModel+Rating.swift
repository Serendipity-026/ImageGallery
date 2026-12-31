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
    func batchSetColorLabel(_ color: String?) {
        let selected = selectedPhotosInVisible
        let photos = selected.filter { $0.colorLabel != color }
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext() else { return }
        let previous = photos.map(\.colorLabel)
        let updated = Array(repeating: color, count: photos.count)
        func apply(_ values: [String?]) -> Bool {
            for (photo, value) in zip(photos, values) { photo.colorLabel = value }
            guard context.saveWithLog(onError: { [weak self] error in
                self?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setColorLabel, underlying: error)
                )
            }) else { return false }
            self.invalidatePhotoData()
            self.reconcileSelectionToVisiblePhotos()
            return true
        }
        guard apply(updated) else {
            for (photo, value) in zip(photos, previous) { photo.colorLabel = value }
            return
        }
        undoManager.registerUndoOnlyResult(
            description: String(localized: "colorLabelUndo", defaultValue: "设置色标"),
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: {
                guard apply(previous) else {
                    for (photo, value) in zip(photos, updated) { photo.colorLabel = value }
                    return false
                }
                return true
            },
            redo: {
                guard apply(updated) else {
                    for (photo, value) in zip(photos, previous) { photo.colorLabel = value }
                    return false
                }
                return true
            }
        )
        guard selected.count > 1 else { return }
        dependencies.actions.enqueueToast(
            Copy.Batch.toastColorLabel(photos.count, colorName: color.map { PhotoColorLabelPresentation.name(for: $0) }),
            .success,
            .normal,
            undoManager.undoActionForCurrentEntry(),
            coalescingKey: "batch.colorLabel"
        )
    }
    /// 批量评分完成后提供可恢复失败的撤销与重做。
    func batchSetRating(_ rating: Int) {
        let selected = selectedPhotosInVisible
        let photosToRate = selected.filter { $0.rating != rating }
        guard !photosToRate.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let originalRatings = photosToRate.map { $0.rating }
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
        let description = Copy.Batch.undoRate(rating)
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
        guard selected.count > 1 else { return }
        dependencies.actions.enqueueToast(
            Copy.Batch.toastRated(photosToRate.count, rating: rating),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.rating"
        )
    }
}
