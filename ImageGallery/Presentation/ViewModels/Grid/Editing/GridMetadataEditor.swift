//
//  GridMetadataEditor.swift
//  ImageGallery
//
//  Metadata edits (rating, color label, tags, notes, capture date) applied to
//  the grid's current selection. The editor owns no state: each operation
//  mutates SwiftData models, refreshes the grid snapshot, and registers a
//  database-aware undo entry. Call sites reach it through `grid.metadataEditor`.
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
struct GridMetadataEditor {
    let grid: GridViewModel

    // MARK: - Rating and color label

    func batchSetColorLabel(_ color: String?) {
        let selected = grid.selectedPhotosInVisible
        let photos = selected.filter { $0.colorLabel != color }
        guard !photos.isEmpty, let context = grid.dependencies.state.library.modelContext() else { return }
        let previous = photos.map(\.colorLabel)
        let updated = Array(repeating: color, count: photos.count)
        func apply(_ values: [String?], on model: GridViewModel) -> Bool {
            for (photo, value) in zip(photos, values) { photo.colorLabel = value }
            guard context.saveWithLog(onError: { [weak model] error in
                model?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setColorLabel, underlying: error)
                )
            }) else { return false }
            model.invalidatePhotoData()
            model.reconcileSelectionToVisiblePhotos()
            return true
        }
        guard apply(updated, on: grid) else {
            for (photo, value) in zip(photos, previous) { photo.colorLabel = value }
            return
        }
        grid.undoManager.registerUndoOnlyResult(
            description: String(localized: "colorLabelUndo", defaultValue: "设置色标"),
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: { [self] in
                guard apply(previous, on: grid) else {
                    for (photo, value) in zip(photos, updated) { photo.colorLabel = value }
                    return false
                }
                return true
            },
            redo: { [self] in
                guard apply(updated, on: grid) else {
                    for (photo, value) in zip(photos, previous) { photo.colorLabel = value }
                    return false
                }
                return true
            }
        )
        guard selected.count > 1 else { return }
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastColorLabel(photos.count, colorName: color.map { PhotoColorLabelPresentation.name(for: $0) }),
            .success,
            .normal,
            grid.undoManager.undoActionForCurrentEntry(),
            coalescingKey: "batch.colorLabel"
        )
    }

    /// Batch rating registers undo/redo with rollback when persistence fails.
    func batchSetRating(_ rating: Int) {
        let selected = grid.selectedPhotosInVisible
        let photosToRate = selected.filter { $0.rating != rating }
        guard !photosToRate.isEmpty, let modelContext = grid.dependencies.state.library.modelContext() else { return }
        let originalRatings = photosToRate.map { $0.rating }
        let updatedRatings = Array(repeating: rating, count: photosToRate.count)

        func apply(_ values: [Int], on model: GridViewModel) -> Bool {
            for (photo, value) in zip(photosToRate, values) { photo.rating = value }
            guard modelContext.saveWithLog(onError: { [weak model] error in
                model?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setRating, underlying: error)
                )
            }) else { return false }
            model.invalidatePhotoData()
            model.reconcileSelectionToVisiblePhotos()
            return true
        }

        guard apply(updatedRatings, on: grid) else {
            for (photo, value) in zip(photosToRate, originalRatings) { photo.rating = value }
            return
        }
        let description = Copy.Batch.undoRate(rating)
        grid.undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: Set(photosToRate.map(\.id)),
            undo: { [self] in
                guard apply(originalRatings, on: grid) else {
                    for (photo, value) in zip(photosToRate, updatedRatings) { photo.rating = value }
                    return false
                }
                return true
            },
            redo: { [self] in
                guard apply(updatedRatings, on: grid) else {
                    for (photo, value) in zip(photosToRate, originalRatings) { photo.rating = value }
                    return false
                }
                return true
            },
            coalesceId: "rate"
        )
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        // A single photo's rating is already visible in the grid and the
        // inspector, so a success toast would only add noise. Batch changes
        // stay toasted because the affected photos may be scrolled away.
        guard selected.count > 1 else { return }
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastRated(photosToRate.count, rating: rating),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.rating"
        )
    }

    // MARK: - Note

    /// Persists one note edit and registers a database-aware undo/redo entry.
    /// The caller keeps its draft when this succeeds and restores its last
    /// committed value when it returns `false`.
    @discardableResult
    func updateNote(for photo: Photo, to newNote: String) -> Bool {
        let oldNote = photo.note
        guard oldNote != newNote else { return true }
        guard let modelContext = grid.dependencies.state.library.modelContext() else { return false }

        guard Self.persistNote(
            newNote,
            for: photo,
            modelContext: modelContext,
            on: grid
        ) else { return false }

        grid.undoManager.registerUndoOnlyResult(
            description: Copy.Detail.undoEditNote,
            affectedPhotoIDs: [photo.id],
            undo: { [weak grid, weak photo] in
                guard let grid, let photo, let context = grid.dependencies.state.library.modelContext() else { return false }
                return Self.persistNote(
                    oldNote,
                    for: photo,
                    modelContext: context,
                    on: grid
                )
            },
            redo: { [weak grid, weak photo] in
                guard let grid, let photo, let context = grid.dependencies.state.library.modelContext() else { return false }
                return Self.persistNote(
                    newNote,
                    for: photo,
                    modelContext: context,
                    on: grid
                )
            }
        )
        return true
    }

    @discardableResult
    private static func persistNote(
        _ note: String,
        for photo: Photo,
        modelContext: ModelContext,
        on grid: GridViewModel
    ) -> Bool {
        let saved = PhotoNotePersistence.apply(note, to: photo) {
            modelContext.saveWithLog { [weak grid] error in
                grid?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setNote, underlying: error)
                )
            }
        }
        grid.invalidatePhotoData()
        return saved
    }

    // MARK: - Tags

    /// Applies a tag membership choice to the complete current selection.
    /// This is deliberately transactional: a failed save restores every
    /// relationship and does not publish an undo entry.
    @discardableResult
    func batchSetTagMembership(_ tag: Tag, shouldContain: Bool) -> Bool {
        setTagMembership(for: grid.selectedPhotosInVisible, tag: tag, shouldContain: shouldContain)
    }

    @discardableResult
    func setTagMembership(for candidates: [Photo], tag: Tag, shouldContain: Bool) -> Bool {
        guard !candidates.isEmpty, let context = grid.dependencies.state.library.modelContext() else { return false }
        let photos = candidates.filter { photo in
            photo.tags.contains(where: { $0.id == tag.id }) != shouldContain
        }
        guard !photos.isEmpty else { return true }
        let previousMembership = Array(repeating: !shouldContain, count: photos.count)

        func apply(_ membership: [Bool]) {
            for (photo, shouldHaveTag) in zip(photos, membership) {
                let hasTag = photo.tags.contains(where: { $0.id == tag.id })
                if shouldHaveTag, !hasTag {
                    photo.tags.append(tag)
                } else if !shouldHaveTag, hasTag {
                    photo.tags.removeAll { $0.id == tag.id }
                }
            }
        }

        let editedMembership = Array(repeating: shouldContain, count: photos.count)
        apply(editedMembership)
        guard context.saveWithLog(onError: { [weak grid] error in
            grid?.dependencies.actions.presentError(
                GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error)
            )
        }) else {
            apply(previousMembership)
            return false
        }
        grid.invalidatePhotoData()
        grid.reconcileSelectionToVisiblePhotos()

        let description = shouldContain ? Copy.Detail.undoAddTag(tag.name) : Copy.Detail.undoRemoveTag(tag.name)
        grid.undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: { [weak grid] in
                guard let grid, let context = grid.dependencies.state.library.modelContext() else { return false }
                apply(previousMembership)
                guard context.saveWithLog() else {
                    apply(editedMembership)
                    return false
                }
                grid.invalidatePhotoData()
                grid.reconcileSelectionToVisiblePhotos()
                return true
            },
            redo: { [weak grid] in
                guard let grid, let context = grid.dependencies.state.library.modelContext() else { return false }
                apply(editedMembership)
                guard context.saveWithLog() else {
                    apply(previousMembership)
                    return false
                }
                grid.invalidatePhotoData()
                grid.reconcileSelectionToVisiblePhotos()
                return true
            }
        )
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastTagMembership(photos.count, tagName: tag.name, isAdded: shouldContain),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.tagMembership:\(tag.id)"
        )
        return true
    }

    @discardableResult
    func addDroppedPhotos(_ urls: [URL], tag: Tag) -> Bool {
        let photos = grid.libraryPhotos(matchingDroppedFileURLs: urls)
        let actionablePhotos = photos.filter { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard !actionablePhotos.isEmpty else { return false }
        return setTagMembership(for: actionablePhotos, tag: tag, shouldContain: true)
    }

    func actionableSelectedPhotoCount(forAdding tag: Tag) -> Int {
        grid.selectedPhotosInVisible.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
    }

    /// Adds a tag to the selected photos, creating the tag when it does not exist yet.
    @discardableResult
    func batchAddTag(_ name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        let photos = grid.selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = grid.dependencies.state.library.modelContext() else { return 0 }

        // 1) Find or create the tag (case-insensitive match against existing tags).
        let tag: Tag
        if let existing = grid.allTags.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            tag = existing
        } else {
            tag = Tag(name: trimmed)
            modelContext.insert(tag)
            // Keep the allTags cache in sync so later .first(where:) lookups see it.
            grid.allTags.append(tag)
        }

        let addedCount = photos.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard addedCount > 0 else { return 0 }
        return setTagMembership(for: photos, tag: tag, shouldContain: true) ? addedCount : 0
    }

    /// Adds an existing tag to the selected photos.
    @discardableResult
    func batchAddTag(_ tag: Tag) -> Int {
        let photos = grid.selectedPhotosInVisible
        guard !photos.isEmpty else { return 0 }
        let addedCount = photos.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard addedCount > 0 else { return 0 }
        return setTagMembership(for: photos, tag: tag, shouldContain: true) ? addedCount : 0
    }
}

extension GridViewModel {
    /// Metadata edits bound to this grid model (rating, tags, notes, capture date).
    var metadataEditor: GridMetadataEditor { GridMetadataEditor(grid: self) }
}

/// Keeps save-failure rollback small and independently testable. Rolling back
/// the whole SwiftData context here would also discard unrelated pending work.
@MainActor
enum PhotoNotePersistence {
    static func apply(
        _ note: String,
        to photo: Photo,
        save: () -> Bool
    ) -> Bool {
        let previousNote = photo.note
        photo.note = note
        guard save() else {
            photo.note = previousNote
            return false
        }
        return true
    }
}
