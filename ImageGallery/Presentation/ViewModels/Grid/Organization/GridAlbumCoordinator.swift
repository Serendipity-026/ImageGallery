//
//  GridAlbumCoordinator.swift
//  ImageGallery
//
//  Album and folder membership operations for the grid selection: moving
//  photos between folders, adding/removing album membership, drag-and-drop
//  onto albums and the new-project prompt. Each mutation registers one undo
//  entry and reports through the owning model. Reach it through
//  `grid.albumCoordinator`.
//

import SwiftData
import SwiftUI

@MainActor
struct GridAlbumCoordinator {
    let grid: GridViewModel

    func beginProjectCreation(parentID: UUID? = nil) {
        guard !grid.showingNewFolderAlert, !grid.showingNewTagAlert else { return }
        grid.newFolderName = ""
        grid.newFolderParentID = parentID
        grid.showingNewFolderAlert = true
    }

    func batchMove(to folder: Folder?) {
        let photosToMove = grid.selectedPhotosInVisible.filter { $0.folder?.id != folder?.id }
        guard !photosToMove.isEmpty, let modelContext = grid.dependencies.state.library.modelContext() else { return }
        let oldFolders = photosToMove.map { $0.folder }
        let count = photosToMove.count
        let folderName = folder?.name ?? Copy.Batch.folderNameUnfiledFallback

        let destinations = Array(repeating: folder, count: count)
        func apply(_ target: GridViewModel?, _ folders: [Folder?], destination: String?) -> Bool {
            guard let target else { return false }
            let previous = photosToMove.map(\.folder)
            for (photo, targetFolder) in zip(photosToMove, folders) { photo.folder = targetFolder }
            guard modelContext.saveWithLog(onError: { error in
                target.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
                    operation: .assign, folderName: destination, underlying: error
                ))
            }) else {
                for (photo, previousFolder) in zip(photosToMove, previous) { photo.folder = previousFolder }
                return false
            }
            target.invalidatePhotoData()
            target.reconcileSelectionToVisiblePhotos()
            return true
        }
        guard apply(grid, destinations, destination: folderName) else { return }
        grid.undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoMoveToFolder(count, folderName: folderName),
            affectedPhotoIDs: Set(photosToMove.map(\.id)),
            undo: { [weak grid] in apply(grid, oldFolders, destination: nil) },
            redo: { [weak grid] in apply(grid, destinations, destination: folderName) }
        )
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastMovedToFolder(count, folderName: folderName),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.moveFolder"
        )
    }

    func batchAdd(to album: Folder) {
        changeAlbumMembership(photos: grid.selectedPhotosInVisible, album: album, shouldBelong: true)
    }

    func batchRemove(from album: Folder) {
        changeAlbumMembership(photos: grid.selectedPhotosInVisible, album: album, shouldBelong: false)
    }

    func setAlbumMembership(for photos: [Photo], album: Folder, shouldBelong: Bool) {
        changeAlbumMembership(photos: photos, album: album, shouldBelong: shouldBelong)
    }

    func actionableSelectedPhotoCount(forAddingTo album: Folder) -> Int {
        actionableAlbumMembershipPhotos(
            grid.selectedPhotosInVisible,
            album: album,
            shouldBelong: true
        ).count
    }

    /// Resolves file URLs emitted by the native grid drag source back to the
    /// library records. External files deliberately do not match here: they
    /// remain an import drop, never an accidental album assignment.
    func libraryPhotos(matchingDroppedFileURLs urls: [URL]) -> [Photo] {
        let paths = Set(urls.map { $0.standardizedFileURL.path })
        return grid.allPhotos.filter { paths.contains($0.fileURL.standardizedFileURL.path) }
    }

    @discardableResult
    func addDroppedPhotos(_ urls: [URL], to album: Folder) -> Bool {
        let photos = libraryPhotos(matchingDroppedFileURLs: urls)
        let actionablePhotos = actionableAlbumMembershipPhotos(photos, album: album, shouldBelong: true)
        guard !actionablePhotos.isEmpty else { return false }
        changeAlbumMembership(
            photos: actionablePhotos,
            album: album,
            shouldBelong: true,
            clearsSelection: false
        )
        return true
    }

    func batchSetAlbumMembership(_ album: Folder, shouldBelong: Bool) {
        changeAlbumMembership(
            photos: grid.selectedPhotosInVisible,
            album: album,
            shouldBelong: shouldBelong,
            clearsSelection: false
        )
    }

    func createAlbum(_ album: Folder, including photos: [Photo]) -> Bool {
        changeAlbumMembership(photos: photos, album: album, shouldBelong: true, createAlbum: true)
    }

    @discardableResult
    private func changeAlbumMembership(
        photos: [Photo],
        album: Folder,
        shouldBelong: Bool,
        clearsSelection: Bool = false,
        createAlbum: Bool = false
    ) -> Bool {
        let actionablePhotos = actionableAlbumMembershipPhotos(photos, album: album, shouldBelong: shouldBelong)
        guard !actionablePhotos.isEmpty, let modelContext = grid.dependencies.state.library.modelContext() else { return false }
        let photoIDs = Set(actionablePhotos.map(\.id))
        let albumID = album.id
        let albumName = album.name
        let container = modelContext.container
        let apply: @MainActor (Bool, Folder?) -> Bool = { [weak grid] membership, newAlbum in
            guard let grid else { return false }
            do {
                let memberships = try PhotoAlbumMembershipService.setMembership(
                    photoIDs: photoIDs, albumID: albumID,
                    shouldBelong: membership, in: container, inserting: newAlbum
                )
                grid.replaceAlbumMemberships(memberships)
                if clearsSelection {
                    grid.selection = .empty
                } else {
                    grid.reconcileSelectionToVisiblePhotos()
                }
                return true
            } catch {
                grid.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
                    operation: membership ? .assign : .remove,
                    folderName: albumName,
                    underlying: error
                ))
                return false
            }
        }

        let verb = shouldBelong ? Copy.Navigation.addToAlbum : Copy.Navigation.removeFromFolder
        let description = "\(verb) \(albumName)"
        guard apply(shouldBelong, createAlbum ? album : nil) else { return false }
        grid.undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: photoIDs,
            undo: { apply(!shouldBelong, nil) },
            redo: { apply(shouldBelong, nil) }
        )
        let undoAction = grid.undoManager.undoActionForCurrentEntry()
        grid.dependencies.actions.enqueueToast(
            Copy.Batch.toastAlbumMembership(actionablePhotos.count, albumName: albumName, isAdded: shouldBelong),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.albumMembership:\(albumID)"
        )
        return true
    }

    private func actionableAlbumMembershipPhotos(
        _ photos: [Photo],
        album: Folder,
        shouldBelong: Bool
    ) -> [Photo] {
        photos.filter { photo in
            grid.albumIndex.albumIDsByPhotoID[photo.id, default: []].contains(album.id) != shouldBelong
        }
    }
}
