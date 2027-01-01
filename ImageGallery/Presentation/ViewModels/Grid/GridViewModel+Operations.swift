import Foundation
import SwiftUI

/// Directional selection movement shared by the window-level keyboard
/// fallback and the AppKit grid's own directional navigation.
nonisolated enum GridSelectionMove: Sendable {
    case left
    case right
    case up
    case down
}

extension GridViewModel {

    // MARK: - 单张操作

    /// 进入沉浸式查看；`immersivePhotoID` 是单一真相源。
    @discardableResult
    func enterImmersive(_ photo: Photo) -> Bool {
        guard visiblePhotos.contains(where: { $0.id == photo.id }) else { return false }
        if LibraryMediaKind.candidate(for: photo.fileURL) == .webLink {
            if !selection.contains(photo.id) { selection = selection.selectingSingle(photo.id) }
            let opener = ExternalMediaOpener()
            let result = opener.openWebLocation(at: photo.fileURL)
            switch result {
            case .success: return true
            case .failure:
                dependencies.actions.presentError(GalleryError.externalMediaOpenFailed(filename: photo.filename))
                return false
            }
        }
        if immersivePhotoID == nil {
            viewerReturnSelection = selection.isMultiSelect && selection.contains(photo.id) ? selection : nil
        }
        PerformanceSignposts.viewerRequested()
        keyboardFocusedPhotoID = nil
        selection = selection.selectingSingle(photo.id)
        scrollAnchorPhotoID = photo.id.uuidString
        immersivePhotoID = photo.id
        return true
    }

    /// 退出沉浸式查看。
    func exitImmersive() {
        let returningPhotoID = immersivePhotoID
        let batch = viewerReturnSelection
        immersivePhotoID = nil
        if let batch {
            // Recheck visibility after edits, filtering or deletion in Viewer.
            let remaining = batch.selectedPhotos(in: visiblePhotos)
            if let first = remaining.first {
                let ids = Set(remaining.map(\.id))
                let anchor = returningPhotoID.flatMap { ids.contains($0) ? $0 : nil }
                    ?? batch.lastSelectedID.flatMap { ids.contains($0) ? $0 : nil }
                    ?? first.id
                selection = ids.count == 1 ? .empty.selectingSingle(anchor)
                    : SelectionState(selectedIDs: ids, lastSelectedID: anchor)
                keyboardFocusedPhotoID = anchor
                return
            }
            if !visiblePhotos.contains(where: { $0.id == returningPhotoID }) {
                selection = .empty
                keyboardFocusedPhotoID = nil
                return
            }
        }
        if let returningPhotoID {
            selection = selection.selectingSingle(returningPhotoID)
            scrollAnchorPhotoID = returningPhotoID.uuidString
            // Returning to the already-mounted native grid should restore the
            // user's keyboard location, not merely reveal the same thumbnail.
            keyboardFocusedPhotoID = returningPhotoID
        } else {
            keyboardFocusedPhotoID = nil
        }
    }

    func enterImmersiveFromSelection() {
        guard let photo = selection.activationTarget(in: visiblePhotos) else { return }
        enterImmersive(photo)
    }

    /// Opens a recent managed photo inside ImageGallery. Recent URLs are
    /// persisted independently from SwiftData, so resolve them against the
    /// current library before changing navigation state.
    @discardableResult
    func openRecentPhoto(at url: URL) -> Bool {
        let targetPath = url.standardizedFileURL.path
        let exactMatch = allPhotos.first(where: {
            $0.fileURL.standardizedFileURL.path == targetPath
        })
        // Older releases persisted the import source URL rather than the
        // managed URL. Migrate that history only when the original filename
        // identifies exactly one library item; ambiguity must not open the
        // wrong photo.
        let legacyMatches = exactMatch == nil
            ? allPhotos.filter { $0.filename == url.lastPathComponent }
            : []
        guard let photo = exactMatch ?? (legacyMatches.count == 1 ? legacyMatches[0] : nil)
        else { return false }

        searchText = ""
        dependencies.actions.navigation.setFilterState(.empty)
        dependencies.actions.navigation.setSidebarSelection(photo.isInTrash ? .recentlyDeleted : .all)
        selection = selection.selectingSingle(photo.id)
        return enterImmersive(photo)
    }

    /// 清除所有筛选。
    func resetFilters() {
        searchText = ""
        dependencies.actions.navigation.setSidebarSelection(.all)
        dependencies.actions.navigation.setFilterState(.empty)
    }

    /// Delete 键处理
    func handleDelete() {
        if !selection.selectedIDs.isEmpty {
            showingBatchDeleteConfirm = true
        } else if singleSelectedPhoto != nil {
            removalCoordinator.deleteSinglePhoto()
        }
    }

    /// 3 视图共用 tap 处理。
    func handleTap(_ photo: Photo) {
        let modifiers = NSEvent.modifierFlags
        let modifier: ClickModifier = {
            if modifiers.contains(.command) { return .command }
            if modifiers.contains(.shift) { return .shift }
            return .plain
        }()
        let photoIDs = visiblePhotos.map { $0.id }
        let outcome = MultiSelectMath.handleTap(
            state: selection,
            photoID: photo.id,
            modifier: modifier,
            photoIDs: photoIDs
        )
        switch outcome {
        case .singleSelect(let s), .toggleMultiSelect(let s), .rangeSelect(let s):
            selection = s
        @unknown default: break
        }
    }

    /// 上一张
    func goPrev() {
        let photos = activeNavigationPhotos
        guard let idx = activeNavigationIndex, idx > 0 else { return }
        let newID = photos[idx - 1].id
        navigate(to: newID)
    }

    /// 下一张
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
    func moveSelection(_ direction: GridSelectionMove) {
        let photos = activeNavigationPhotos
        guard !photos.isEmpty else { return }
        guard let index = activeNavigationIndex else {
            // Match the grid: the first arrow press enters the collection
            // rather than being swallowed when nothing is focused yet.
            navigate(to: photos[0].id)
            return
        }
        let columns = gridColumnCount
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
        if let immersivePhotoID {
            return activeNavigationPhotos.firstIndex(where: { $0.id == immersivePhotoID })
        }
        return navigationIndex
    }

    private var activeNavigationPhotos: [Photo] {
        immersivePhotoID == nil ? visiblePhotos : immersivePhotos
    }

    private func navigate(to photoID: UUID) {
        selection = selection.selectingSingle(photoID)
        scrollAnchorPhotoID = photoID.uuidString
        if immersivePhotoID != nil {
            immersivePhotoID = photoID
        } else {
            keyboardFocusedPhotoID = photoID
        }
    }

    /// ⌘+ 放大
    func zoomIn() {
        if let next = ThumbnailDensity.larger(than: thumbnailSize) {
            settings.thumbnailSize = Double(next.size)
        }
    }

    /// ⌘- 缩小
    func zoomOut() {
        if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
            settings.thumbnailSize = Double(prev.size)
        }
    }

    /// ⌘0 reset zoom — 设回默认缩略图密度。
    func resetThumbnailSize() {
        thumbnailSize = ThumbnailSizingPolicy.defaultSize
    }

}
