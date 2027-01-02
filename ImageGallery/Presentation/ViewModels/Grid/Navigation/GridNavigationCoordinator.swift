//
//  GridNavigationCoordinator.swift
//  ImageGallery
//
//  Grid navigation: entering and leaving the Viewer, previous/next stepping,
//  keyboard row movement, zoom, selection tap handling and recent-photo
//  resolution. Reach it through `grid.navigator`.
//

import Foundation
import SwiftUI

@MainActor
struct GridNavigationCoordinator {
    let grid: GridViewModel

    // MARK: - Single-photo actions

    /// Enters the Viewer; `immersivePhotoID` is the single source of truth.
    @discardableResult
    func enterImmersive(_ photo: Photo) -> Bool {
        guard grid.visiblePhotos.contains(where: { $0.id == photo.id }) else { return false }
        if LibraryMediaKind.candidate(for: photo.fileURL) == .webLink {
            if !grid.selection.contains(photo.id) { grid.selection = grid.selection.selectingSingle(photo.id) }
            let opener = ExternalMediaOpener()
            let result = opener.openWebLocation(at: photo.fileURL)
            switch result {
            case .success: return true
            case .failure:
                grid.dependencies.actions.presentError(GalleryError.externalMediaOpenFailed(filename: photo.filename))
                return false
            }
        }
        if grid.immersivePhotoID == nil {
            grid.viewerReturnSelection = grid.selection.isMultiSelect && grid.selection.contains(photo.id) ? grid.selection : nil
        }
        PerformanceSignposts.viewerRequested()
        grid.keyboardFocusedPhotoID = nil
        grid.selection = grid.selection.selectingSingle(photo.id)
        grid.scrollAnchorPhotoID = photo.id.uuidString
        grid.immersivePhotoID = photo.id
        return true
    }

    /// Leaves the Viewer and restores the previous browsing selection.
    func exitImmersive() {
        let returningPhotoID = grid.immersivePhotoID
        let batch = grid.viewerReturnSelection
        grid.immersivePhotoID = nil
        if let batch {
            // Recheck visibility after edits, filtering or deletion in Viewer.
            let remaining = batch.selectedPhotos(in: grid.visiblePhotos)
            if let first = remaining.first {
                let ids = Set(remaining.map(\.id))
                let anchor = returningPhotoID.flatMap { ids.contains($0) ? $0 : nil }
                    ?? batch.lastSelectedID.flatMap { ids.contains($0) ? $0 : nil }
                    ?? first.id
                grid.selection = ids.count == 1 ? .empty.selectingSingle(anchor)
                    : SelectionState(selectedIDs: ids, lastSelectedID: anchor)
                grid.keyboardFocusedPhotoID = anchor
                return
            }
            if !grid.visiblePhotos.contains(where: { $0.id == returningPhotoID }) {
                grid.selection = .empty
                grid.keyboardFocusedPhotoID = nil
                return
            }
        }
        if let returningPhotoID {
            grid.selection = grid.selection.selectingSingle(returningPhotoID)
            grid.scrollAnchorPhotoID = returningPhotoID.uuidString
            // Returning to the already-mounted native grid should restore the
            // user's keyboard location, not merely reveal the same thumbnail.
            grid.keyboardFocusedPhotoID = returningPhotoID
        } else {
            grid.keyboardFocusedPhotoID = nil
        }
    }

    func enterImmersiveFromSelection() {
        guard let photo = grid.selection.activationTarget(in: grid.visiblePhotos) else { return }
        enterImmersive(photo)
    }

    /// Opens a recent managed photo inside ImageGallery. Recent URLs are
    /// persisted independently from SwiftData, so resolve them against the
    /// current library before changing navigation state.
    @discardableResult
    func openRecentPhoto(at url: URL) -> Bool {
        let targetPath = url.standardizedFileURL.path
        let exactMatch = grid.allPhotos.first(where: {
            $0.fileURL.standardizedFileURL.path == targetPath
        })
        // Older releases persisted the import source URL rather than the
        // managed URL. Migrate that history only when the original filename
        // identifies exactly one library item; ambiguity must not open the
        // wrong photo.
        let legacyMatches = exactMatch == nil
            ? grid.allPhotos.filter { $0.filename == url.lastPathComponent }
            : []
        guard let photo = exactMatch ?? (legacyMatches.count == 1 ? legacyMatches[0] : nil)
        else { return false }

        grid.searchText = ""
        grid.dependencies.actions.navigation.setFilterState(.empty)
        grid.dependencies.actions.navigation.setSidebarSelection(photo.isInTrash ? .recentlyDeleted : .all)
        grid.selection = grid.selection.selectingSingle(photo.id)
        return enterImmersive(photo)
    }

    /// Clears every search and filter.
    func resetFilters() {
        grid.searchText = ""
        grid.dependencies.actions.navigation.setSidebarSelection(.all)
        grid.dependencies.actions.navigation.setFilterState(.empty)
    }

    /// Handles the Delete key for the current selection.
    func handleDelete() {
        if !grid.selection.selectedIDs.isEmpty {
            grid.showingBatchDeleteConfirm = true
        } else if grid.singleSelectedPhoto != nil {
            grid.removalCoordinator.deleteSinglePhoto()
        }
    }

    /// Tap handling shared by grid, list and Viewer.
    func handleTap(_ photo: Photo) {
        let modifiers = NSEvent.modifierFlags
        let modifier: ClickModifier = {
            if modifiers.contains(.command) { return .command }
            if modifiers.contains(.shift) { return .shift }
            return .plain
        }()
        let photoIDs = grid.visiblePhotos.map { $0.id }
        let outcome = MultiSelectMath.handleTap(
            state: grid.selection,
            photoID: photo.id,
            modifier: modifier,
            photoIDs: photoIDs
        )
        switch outcome {
        case .singleSelect(let s), .toggleMultiSelect(let s), .rangeSelect(let s):
            grid.selection = s
        @unknown default: break
        }
    }

    /// Previous photo.
    func goPrev() {
        let photos = activeNavigationPhotos
        guard let idx = activeNavigationIndex, idx > 0 else { return }
        let newID = photos[idx - 1].id
        navigate(to: newID)
    }

    /// Next photo.
    func goNext() {
        let photos = activeNavigationPhotos
        guard let idx = activeNavigationIndex, idx < photos.count - 1 else { return }
        let newID = photos[idx + 1].id
        navigate(to: newID)
    }

    /// Direction-aware movement for the window-level keyboard fallback. It
    /// mirrors the AppKit grid's own arrow handling so both surfaces behave
    /// identically: Left/Right step by one item, Up/Down step by a full row,
    /// a missing anchor enters at the first item, and every move is clamped
    /// instead of wrapping.
    func moveSelection(_ direction: GridSelectionMove, columns: Int) {
        let photos = activeNavigationPhotos
        guard !photos.isEmpty else { return }
        guard let index = activeNavigationIndex else {
            // Match the grid: the first arrow press enters the collection
            // rather than being swallowed when nothing is focused yet.
            navigate(to: photos[0].id)
            return
        }
        let step: Int
        switch direction {
        case .left: step = -1
        case .right: step = 1
        case .up: step = -columns
        case .down: step = columns
        }
        let target = min(max(index + step, 0), photos.count - 1)
        guard target != index else { return }
        navigate(to: photos[target].id)
    }

    private var activeNavigationIndex: Int? {
        if let immersiveID = grid.immersivePhotoID {
            return activeNavigationPhotos.firstIndex(where: { $0.id == immersiveID })
        }
        return grid.navigationIndex
    }

    private var activeNavigationPhotos: [Photo] {
        grid.immersivePhotoID == nil ? grid.visiblePhotos : grid.immersivePhotos
    }

    private func navigate(to photoID: UUID) {
        grid.selection = grid.selection.selectingSingle(photoID)
        grid.scrollAnchorPhotoID = photoID.uuidString
        if grid.immersivePhotoID != nil {
            grid.immersivePhotoID = photoID
        } else {
            grid.keyboardFocusedPhotoID = photoID
        }
    }

    /// ⌘+ zoom in.
    func zoomIn() {
        if let next = ThumbnailDensity.larger(than: grid.thumbnailSize) {
            grid.settings.thumbnailSize = Double(next.size)
        }
    }

    /// ⌘- zoom out.
    func zoomOut() {
        if let prev = ThumbnailDensity.smaller(than: grid.thumbnailSize) {
            grid.settings.thumbnailSize = Double(prev.size)
        }
    }

    /// ⌘0 reset zoom to the default thumbnail size.
    func resetThumbnailSize() {
        grid.thumbnailSize = ThumbnailSizingPolicy.defaultSize
    }
}
