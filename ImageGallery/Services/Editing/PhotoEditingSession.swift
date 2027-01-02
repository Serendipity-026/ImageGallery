//
//  PhotoEditingSession.swift
//  ImageGallery
//
//  Sheet-owned edit targets and deletion protection for photo editing.
//

import Foundation
import SwiftData

/// Sheet-owned targets and deletion protection. Construction has no global
/// side effects: SwiftUI may construct unused @State initial values on redraw.
@MainActor
final class PhotoEditingSession {
    let photos: [Photo]
    private var protections: [LibraryMutationPublication.DraftToken] = []
    private var isActive = false

    init(photos: [Photo]) {
        var seen = Set<PersistentIdentifier>()
        self.photos = photos.filter { seen.insert($0.persistentModelID).inserted }
    }

    /// Idempotent for repeated appearance; never consult current grid selection.
    func begin() {
        guard !isActive else { return }
        isActive = true
        var groups: [ObjectIdentifier: (ModelContext, Set<UUID>)] = [:]
        for photo in photos {
            guard let context = photo.modelContext else { continue }
            let key = ObjectIdentifier(context)
            if groups[key] == nil { groups[key] = (context, []) }
            groups[key]?.1.insert(photo.id)
        }
        protections = groups.values.map { context, ids in
            LibraryMutationPublication.beginDraft(affecting: ids, in: context)
        }
    }

    /// Save success, explicit cancel and disappearance all release only this
    /// editor's protection. Failed saves leave the session active for retry.
    func end() {
        for protection in protections { protection.end() }
        protections.removeAll()
        isActive = false
    }

    /// Use the frozen targets. A failed write keeps protection and permits
    /// retry; a successful write ends the session exactly once.
    @discardableResult
    func apply(_ action: ([Photo]) -> Bool) -> Bool {
        guard isActive, !photos.isEmpty, action(photos) else { return false }
        end()
        return true
    }
}
