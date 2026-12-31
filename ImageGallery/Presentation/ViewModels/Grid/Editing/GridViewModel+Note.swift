//
//  GridViewModel+Note.swift
//  ImageGallery
//
//  Single-photo note persistence used by the Viewer Inspector.
//

import Foundation
import SwiftData

extension GridViewModel {
    /// Persists one note edit and registers a database-aware undo/redo entry.
    /// The caller keeps its draft when this succeeds and restores its last
    /// committed value when it returns `false`.
    @discardableResult
    func updateNote(for photo: Photo, to newNote: String) -> Bool {
        let oldNote = photo.note
        guard oldNote != newNote else { return true }
        guard let modelContext = dependencies.state.library.modelContext() else { return false }

        guard persistNote(
            newNote,
            for: photo,
            modelContext: modelContext
        ) else { return false }

        undoManager.registerUndoOnlyResult(
            description: Copy.Detail.undoEditNote,
            affectedPhotoIDs: [photo.id],
            undo: { [weak self, weak photo] in
                guard let self, let photo, let context = self.dependencies.state.library.modelContext() else { return false }
                return self.persistNote(
                    oldNote,
                    for: photo,
                    modelContext: context
                )
            },
            redo: { [weak self, weak photo] in
                guard let self, let photo, let context = self.dependencies.state.library.modelContext() else { return false }
                return self.persistNote(
                    newNote,
                    for: photo,
                    modelContext: context
                )
            }
        )
        return true
    }

    @discardableResult
    private func persistNote(
        _ note: String,
        for photo: Photo,
        modelContext: ModelContext
    ) -> Bool {
        let saved = PhotoNotePersistence.apply(note, to: photo) {
            modelContext.saveWithLog { [weak self] error in
                self?.dependencies.actions.presentError(
                    GalleryError.photoMetadataUpdateFailed(operation: .setNote, underlying: error)
                )
            }
        }
        invalidatePhotoData()
        return saved
    }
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
