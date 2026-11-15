import Foundation

/// Pure navigation policy for an already committed permanent deletion.
/// Prefer the next surviving visible photo, then the previous one. Empty
/// collections close Viewer; unrelated selection and anchors are preserved.
nonisolated struct PhotoRemovalReconciliation {
    let selection: SelectionState
    let immersivePhotoID: UUID?
    let keyboardFocusedPhotoID: UUID?
    let scrollAnchorPhotoID: String?

    init(
        orderedPhotoIDs: [UUID], removed: Set<UUID>, selection: SelectionState,
        immersivePhotoID: UUID?, keyboardFocusedPhotoID: UUID?, scrollAnchorPhotoID: String?
    ) {
        func replacement(for id: UUID) -> UUID? {
            guard let index = orderedPhotoIDs.firstIndex(of: id) else {
                return orderedPhotoIDs.first { !removed.contains($0) }
            }
            return orderedPhotoIDs.dropFirst(index + 1).first { !removed.contains($0) }
                ?? orderedPhotoIDs.prefix(index).last { !removed.contains($0) }
        }
        let remainingSelection = selection.selectedIDs.subtracting(removed)
        let nextRangeAnchor = selection.lastSelectedID.flatMap { id -> UUID? in
            guard removed.contains(id) else { return id }
            if let nearby = replacement(for: id), remainingSelection.contains(nearby) { return nearby }
            return orderedPhotoIDs.first { remainingSelection.contains($0) }
        }
        var nextSelection = SelectionState(
            selectedIDs: remainingSelection,
            lastSelectedID: nextRangeAnchor,
            selectedPhotoID: selection.selectedPhotoID.flatMap { removed.contains($0) ? nil : $0 }
        )
        if let id = immersivePhotoID, removed.contains(id) {
            self.immersivePhotoID = replacement(for: id)
            if let next = self.immersivePhotoID {
                nextSelection = SelectionState(selectedIDs: [next], lastSelectedID: next, selectedPhotoID: next)
            }
        } else { self.immersivePhotoID = immersivePhotoID }
        self.selection = nextSelection
        self.keyboardFocusedPhotoID = keyboardFocusedPhotoID.flatMap {
            removed.contains($0) ? replacement(for: $0) : $0
        }
        if let text = scrollAnchorPhotoID, let id = UUID(uuidString: text), removed.contains(id) {
            self.scrollAnchorPhotoID = replacement(for: id)?.uuidString
        } else { self.scrollAnchorPhotoID = scrollAnchorPhotoID }
    }
}
