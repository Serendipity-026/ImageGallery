//
//  MarkupPersistence.swift
//  ImageGallery
//
//  SwiftData persistence for markup drawings.
//
//  MarkupService owns the AppKit rendering/serialization path; this type owns
//  the context save and undo registration so the feature layer does not reach
//  into SwiftData directly.
//

import Foundation
import SwiftData
import os

enum MarkupPersistence {
    @MainActor
    /// Saves markup data and reports save failures through the optional callback.
    /// The in-memory value is restored when persistence fails.
    @discardableResult
    static func save(
        _ data: Data,
        to photo: Photo,
        in context: ModelContext,
        undoManager: ImageGalleryUndoManager? = nil,
        onError: ((Error) -> Void)? = nil
    ) -> Bool {
        let oldData = photo.markupData
        photo.markupData = data
        do {
            try context.save()
            undoManager?.registerUndoOnly(
                description: Copy.undoMarkup(1),
                affectedPhotoIDs: [photo.id],
                undo: {
                    photo.markupData = oldData
                    try? context.save()
                },
                coalesceId: "markup"
            )
            return true
        } catch {
            photo.markupData = oldData
            Logger.swiftData.error("failed to save markupData: \(error.localizedDescription, privacy: .private)")
            onError?(error)
            return false
        }
    }
}
