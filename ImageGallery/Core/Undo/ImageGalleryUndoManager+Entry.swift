//
//  ImageGalleryUndoManager+Entry.swift
//  ImageGallery
//
//  Undo stack entry.
//

import Foundation

// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void closure (undo/redo callback), Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch
// Sync discipline: owned by the @MainActor ImageGalleryUndoManager; undo/redo closures run on the main actor only.
struct Entry: @unchecked Sendable {
    let id = UUID()
    let description: String
    /// `false` means the operation could not be completed and must remain on
    /// its current stack so the user can retry it after resolving the error.
    let undo: () -> Bool
    /// nil means this action cannot be replayed safely and must not expose Redo.
    let redo: (() -> Bool)?
    let coalesceId: String?  // 同 op 合并 key (e.g. "rotate"/"rate")
    let timestamp: Date      // 时间窗比较用
    var asyncUndo: (@MainActor () async -> Bool)? = nil
    var asyncRedo: (@MainActor () async -> Bool)? = nil
    var affectedPhotoIDs: Set<UUID> = []

    var supportsRedo: Bool { redo != nil || asyncRedo != nil }

    /// Combines ordinary in-memory entries without losing either inverse.
    /// Result-reporting file/database transactions are intentionally kept as
    /// individual entries: a failed partial compound operation is not safe to
    /// replay as one unit.
    func coalesced(with newer: Entry) -> Entry? {
        guard asyncUndo == nil, asyncRedo == nil,
              newer.asyncUndo == nil, newer.asyncRedo == nil,
              redo != nil, newer.redo != nil else { return nil }
        return Entry(
            description: newer.description,
            undo: { newer.undo() && self.undo() },
            redo: { self.redo?() == true && newer.redo?() == true },
            coalesceId: newer.coalesceId,
            timestamp: newer.timestamp,
            affectedPhotoIDs: affectedPhotoIDs.union(newer.affectedPhotoIDs)
        )
    }
}
