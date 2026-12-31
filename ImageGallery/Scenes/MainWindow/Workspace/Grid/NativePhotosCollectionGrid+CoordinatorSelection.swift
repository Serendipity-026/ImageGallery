import AppKit
import SwiftUI

extension NativePhotosCollectionGrid.Coordinator {
        func handleMarqueeStateChange(isActive: Bool) {
            if isActive {
                isMarqueeSettling = true
                return
            }
            // The final selection is published before `endMarquee`. Let any
            // in-flight SwiftUI update from the transient empty selection pass
            // by, then resume normal synchronization on the next turn.
            DispatchQueue.main.async { [weak self] in
                self?.isMarqueeSettling = false
            }
        }

        var initialTarget: UUID? {
            selectedIDs.count == 1 ? selectedIDs.first : scrollAnchorID
        }

        // The first diffable snapshot can precede both the window and the
        // final document size. Only consume the anchor after layout resolves.
        func restoreInitialViewport() {
            let previous = layoutState?.previousViewport
            layoutState?.previousViewport = nil
            guard let target = initialTarget, let index = index(for: target) else { return }
            let path = IndexPath(item: index, section: 0)
            Task { @MainActor [weak self] in
                for _ in 0..<12 {
                    try? await Task.sleep(for: .milliseconds(16))
                    guard let self, initialTarget == target, orderedIDs.indices.contains(index),
                          orderedIDs[index] == target, let collectionView else { return }
                    guard collectionView.window != nil, collectionView.visibleRect.height > 1,
                          let frame = layout?.layoutAttributesForItem(at: path)?.frame,
                          collectionView.bounds.height >= frame.maxY else { continue }
                    if let previous, previous.id == target, previous.bounds.size == collectionView.visibleRect.size,
                       previous.bounds.contains(frame) {
                        collectionView.scroll(previous.bounds.origin)
                        lastScrolledAnchorID = target
                    } else if !collectionView.visibleRect.contains(frame) {
                        collectionView.scrollToVisible(frame)
                        lastScrolledAnchorID = target
                    }
                    restoreNativeKeyboardFocusIfNeeded()
                    return
                }
            }
        }

        func synchronizeSelection() {
            guard let collectionView else { return }
            // While the pointer is down the marquee owns the selection. This
            // snapshot still describes the pre-drag state, so applying it now
            // would clear the rectangle the user is drawing.
            if (collectionView as? NativePhotoCollectionView)?.isTrackingMarquee == true
                || isMarqueeSettling {
                return
            }
            let indexPaths = Set(indices(for: selectedIDs).map { IndexPath(item: $0, section: 0) })
            if collectionView.selectionIndexPaths != indexPaths {
                isSynchronizingSelection = true
                collectionView.selectionIndexPaths = indexPaths
                isSynchronizingSelection = false
                if indexPaths.count == 1 {
                    collectionView.scrollToItems(at: indexPaths, scrollPosition: .nearestVerticalEdge)
                    lastScrolledAnchorID = selectedIDs.first
                }
            }
            synchronizeScrollAnchor()
        }

        func synchronizeScrollAnchor() {
            guard let collectionView,
                  let scrollAnchorID,
                  lastScrolledAnchorID != scrollAnchorID,
                  let index = index(for: scrollAnchorID) else {
                return
            }
            collectionView.scrollToItems(
                at: [IndexPath(item: index, section: 0)],
                scrollPosition: .nearestVerticalEdge
            )
            lastScrolledAnchorID = scrollAnchorID
        }

        func handleDoubleClick(at indexPath: IndexPath) {
            guard orderedIDs.indices.contains(indexPath.item),
                  let photo = photosByID[orderedIDs[indexPath.item]] else {
                return
            }
            onDoubleTap?(photo)
        }

        func handleKeyboardFocusChange(at indexPath: IndexPath?) {
            keyboardFocusedID = indexPath.flatMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            }
            onKeyboardFocusChange?(keyboardFocusedID)
            guard let collectionView else { return }
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem else { continue }
                item.setKeyboardFocused(item.representedPhotoID == keyboardFocusedID)
            }
        }

        /// Consumes ⌫ only when there is something to delete. Returning false
        /// leaves the key on AppKit's normal responder path so an empty grid
        /// never swallows a system beep or a host shortcut.
        /// Forwards unconditionally. `GridViewModel.handleDelete()` already
        /// decides whether there is anything to delete using the SwiftUI-owned
        /// selection, which is the single source of truth; `selectedIDs` here is
        /// a cache filled on the previous `update(from:)`, so testing it first
        /// dropped key presses whenever the two were one pass out of step.
        func handleDeleteKey() -> Bool {
            guard let onDeleteCommand else { return false }
            onDeleteCommand()
            return true
        }

        /// Applies Finder-style directional navigation. The AppKit collection
        /// view only steps linearly and cannot move a full row, so the pure
        /// policy resolves the destination and this method commits it to both
        /// the native selection and the SwiftUI-owned state. Returns whether a
        /// destination existed, so unsupported keys can fall back to AppKit.
        func navigateWithArrowKey(_ keyCode: UInt16) -> Bool {
            guard let collectionView,
                  NativePhotoGridKeyboardNavigationPolicy.isDirectional(keyCode),
                  let columns = layout?.resolvedColumnCount else { return false }

            // A missing (or stale) anchor lets the policy enter at an edge
            // rather than swallowing the first key press.
            let anchorID = keyboardFocusedID ?? selectionAnchorID ?? selectedIDs.first
            let current = anchorID.flatMap { index(for: $0) }
            guard let target = NativePhotoGridKeyboardNavigationPolicy.targetIndex(
                from: current,
                keyCode: keyCode,
                columnCount: columns,
                itemCount: orderedIDs.count
            ) else { return false }

            let targetPath = IndexPath(item: target, section: 0)
            let targetID = orderedIDs[target]
            let targetPaths: Set<IndexPath> = [targetPath]

            // Keep native selection, focus marker, SwiftUI selection and the
            // scroll position in agreement without re-entering the delegate
            // callbacks that would otherwise republish each change separately.
            isSynchronizingSelection = true
            collectionView.selectionIndexPaths = targetPaths
            isSynchronizingSelection = false
            collectionView.scrollToItems(at: targetPaths, scrollPosition: .nearestVerticalEdge)
            lastScrolledAnchorID = targetID

            keyboardFocusedID = targetID
            onKeyboardFocusChange?(targetID)
            for item in collectionView.visibleItems() {
                guard let item = item as? NativePhotoCollectionItem else { continue }
                item.setKeyboardFocused(item.representedPhotoID == targetID)
            }
            onSelectionChange?(SelectionState(
                selectedIDs: [targetID],
                lastSelectedID: targetID,
                selectedPhotoID: targetID
            ))
            return true
        }

        func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
            let isPointerSelection = (collectionView as? NativePhotoCollectionView)?
                .consumePendingPointerSelection(in: indexPaths) ?? false
            if !isSynchronizingSelection, !isPointerSelection {
                handleKeyboardFocusChange(at: collectionView.selectionIndexPaths.first)
            }
            publishNativeSelection(preferredIndexPath: nil)
        }

        func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
            publishNativeSelection(preferredIndexPath: nil)
        }
        func publishNativeSelection(preferredIndexPath: IndexPath?) {
            guard !isSynchronizingSelection, let collectionView else { return }
            let selected = Set(collectionView.selectionIndexPaths.compactMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            })
            let preferredID = preferredIndexPath.flatMap { indexPath in
                orderedIDs.indices.contains(indexPath.item) ? orderedIDs[indexPath.item] : nil
            }
            let singleID = selected.count == 1 ? selected.first : nil
            onSelectionChange?(SelectionState(
                selectedIDs: selected,
                lastSelectedID: preferredID ?? singleID,
                selectedPhotoID: singleID
            ))
        }
}
