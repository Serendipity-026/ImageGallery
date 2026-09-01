import Foundation
import SwiftUI

extension GridViewModel {

    // MARK: - 单张操作

    /// 旋转选中照片 (顺时针 / 逆时针 90°)
    ///   - 写 EXIF orientation 到原文件 (lossy 重编码, JPEG/HEIC 通常不可察觉)
    ///   - 失效 ThumbnailCache (旧 thumbnail 是旧方向)
    ///   - Toast 提示成功数
    ///   - selection 空时 toast 提示用户先选图 (跟 shareSelected 一致 UX)
    ///   - 旋转是 in-place file 修改；undo 通过恢复原 orientation 实现。
    func rotateSelected(clockwise: Bool) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            dependencies.actions.enqueueToast(Copy.toastSelectRotateFirst, .info, .normal, nil)
            return
        }
        // Keep the public call synchronous while heavy metadata work runs asynchronously.
        Task { @MainActor [weak self] in
            await self?.performRotate(photos: photos, clockwise: clockwise)
        }
    }

    /// 旋转选中照片的真正实现 — async, 主线程不阻塞。
    private func performRotate(photos: [Photo], clockwise: Bool) async {
        let urls = photos.map { $0.fileURL }
        let total = photos.count

        // For large batches, show a short progress toast before the final result.
        if total >= 10 {
            dependencies.actions.enqueueToast(
                Copy.toastRotatingProgress(total),
                .info,
                .short,
                nil
            )
        }

        // Read ImageIO metadata off the main actor; the static helper has no self dependency.
        let orientationResults: [PhotoOrientation?] = await Task.detached(priority: .userInitiated) {
            urls.map { GridViewModel.readOrientation(url: $0) }
        }.value

        // Capture original orientations for undo.
    // swift6-mode-scan: ignore sendable_struct_missing 跨域 data model 需要 explicit Sendable 标注
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 Photo (@Model) + PhotoOrientation, SwiftData @Model 非 Sendable, 用 @unchecked escape hatch
        struct Snapshot: @unchecked Sendable { let photo: Photo; let original: PhotoOrientation? }
        let snapshots: [Snapshot] = zip(photos, orientationResults).map { photo, original in
            Snapshot(photo: photo, original: original)
        }

        // File rewrites and disk-cache invalidation run as one background
        // batch. MainActor only prepares value requests and updates UI after
        // the work has completed.
        let requests = zip(photos, orientationResults).map { photo, original in
            PhotoRotationService.Request(
                url: photo.fileURL,
                orientation: clockwise
                    ? (original ?? .up).rotated90Clockwise()
                    : (original ?? .up).rotated90CounterClockwise()
            )
        }
        let results = await PhotoRotationService.applyOrientations(requests)
        let successCount = results.filter { $0 }.count
        refreshThumbnails(for: zip(photos, results).compactMap { photo, didApply in
            didApply ? photo.id : nil
        })
        // Coalesce rapid consecutive rotations into one undo step.
        let capturedSnapshots = snapshots
        let capturedCount = successCount
        let undo: () -> Void = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let undoWork = capturedSnapshots.compactMap { snapshot -> (UUID, PhotoRotationService.Request)? in
                    guard let original = snapshot.original else { return nil }
                    return (
                        snapshot.photo.id,
                        PhotoRotationService.Request(url: snapshot.photo.fileURL, orientation: original)
                    )
                }
                let undoResults = await PhotoRotationService.applyOrientations(undoWork.map(\.1))
                self.refreshThumbnails(for: zip(undoWork, undoResults).compactMap { work, didApply in
                    didApply ? work.0 : nil
                })
            }
        }
        undoManager.registerUndoOnly(description: Copy.undoRotate(capturedCount), undo: undo, coalesceId: "rotate")

        let message = Copy.toastRotated(successCount)
        if successCount < total {
            dependencies.actions.enqueueToast(message, .warning, .long, nil)
        } else if total > 1 {
            let manager = undoManager
            dependencies.actions.enqueueToast(
                message,
                .success,
                .normal,
                { [weak manager] in manager?.undo() },
                coalescingKey: "batch.rotate"
            )
        }
    }

    /// 读 EXIF orientation；nil 表示无 orientation tag (default .up)。
    nonisolated fileprivate static func readOrientation(url: URL) -> PhotoOrientation? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        guard let raw = props[kCGImagePropertyOrientation] as? UInt32 else { return nil }
        return PhotoOrientation(rawValue: raw)
    }

    /// 进入沉浸式查看；`immersivePhotoID` 是单一真相源。
    func enterImmersive(_ photo: Photo) {
        guard visiblePhotos.contains(where: { $0.id == photo.id }) else { return }
        PerformanceSignposts.viewerRequested()
        keyboardFocusedPhotoID = nil
        selection = selection.selectingSingle(photo.id)
        scrollAnchorPhotoID = photo.id.uuidString
        immersivePhotoID = photo.id
    }

    /// 退出沉浸式查看。
    func exitImmersive() {
        let returningPhotoID = immersivePhotoID
        immersivePhotoID = nil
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

    /// 从当前单选进入沉浸式查看。
    func enterImmersiveFromSelection() {
        guard let photo = singleSelectedPhoto else { return }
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
        enterImmersive(photo)
        return immersivePhotoID == photo.id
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
            deleteSinglePhoto()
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
        guard let idx = activeNavigationIndex, idx > 0 else { return }
        let newID = visiblePhotos[idx - 1].id
        navigate(to: newID)
    }

    /// 下一张
    func goNext() {
        guard let idx = activeNavigationIndex, idx < visiblePhotos.count - 1 else { return }
        let newID = visiblePhotos[idx + 1].id
        navigate(to: newID)
    }

    private var activeNavigationIndex: Int? {
        if let immersivePhotoID {
            return visiblePhotos.firstIndex(where: { $0.id == immersivePhotoID })
        }
        return navigationIndex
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
            nativeGridLayoutState.requestZoom(.in, targetWidth: next.size)
            settings.thumbnailSize = Double(next.size)
        }
    }

    /// ⌘- 缩小
    func zoomOut() {
        if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
            nativeGridLayoutState.requestZoom(.out, targetWidth: prev.size)
            settings.thumbnailSize = Double(prev.size)
        }
    }

    /// ⌘0 reset zoom — 设回默认缩略图密度。
    func resetThumbnailSize() {
        thumbnailSize = ThumbnailSizingPolicy.defaultSize
    }

}
