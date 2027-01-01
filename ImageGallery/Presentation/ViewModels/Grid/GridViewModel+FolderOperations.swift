//
//  GridViewModel+FolderOperations.swift
//  ImageGallery
//

import SwiftData
import SwiftUI

extension GridViewModel {
    func beginProjectCreation(parentID: UUID? = nil) {
        guard !showingNewFolderAlert, !showingNewTagAlert else { return }
        newFolderName = ""
        newFolderParentID = parentID
        showingNewFolderAlert = true
    }

    func batchMove(to folder: Folder?) {
        let photosToMove = selectedPhotosInVisible.filter { $0.folder?.id != folder?.id }
        guard !photosToMove.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let oldFolders = photosToMove.map { $0.folder }
        let count = photosToMove.count
        let folderName = folder?.name ?? Copy.Batch.folderNameUnfiledFallback

        let destinations = Array(repeating: folder, count: count)
        func apply(_ grid: GridViewModel?, _ folders: [Folder?], destination: String?) -> Bool {
            guard let grid else { return false }
            let previous = photosToMove.map(\.folder)
            for (photo, target) in zip(photosToMove, folders) { photo.folder = target }
            guard modelContext.saveWithLog(onError: { error in
                grid.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
                    operation: .assign, folderName: destination, underlying: error
                ))
            }) else {
                for (photo, target) in zip(photosToMove, previous) { photo.folder = target }
                return false
            }
            grid.invalidatePhotoData()
            grid.reconcileSelectionToVisiblePhotos()
            return true
        }
        guard apply(self, destinations, destination: folderName) else { return }
        undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoMoveToFolder(count, folderName: folderName),
            affectedPhotoIDs: Set(photosToMove.map(\.id)),
            undo: { [weak self] in apply(self, oldFolders, destination: nil) },
            redo: { [weak self] in apply(self, destinations, destination: folderName) }
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.Batch.toastMovedToFolder(count, folderName: folderName),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.moveFolder"
        )
    }

    func batchAdd(to album: Folder) {
        changeAlbumMembership(photos: selectedPhotosInVisible, album: album, shouldBelong: true)
    }

    func batchRemove(from album: Folder) {
        changeAlbumMembership(photos: selectedPhotosInVisible, album: album, shouldBelong: false)
    }

    func setAlbumMembership(for photos: [Photo], album: Folder, shouldBelong: Bool) {
        changeAlbumMembership(photos: photos, album: album, shouldBelong: shouldBelong)
    }

    func actionableSelectedPhotoCount(forAddingTo album: Folder) -> Int {
        actionableAlbumMembershipPhotos(
            selectedPhotosInVisible,
            album: album,
            shouldBelong: true
        ).count
    }

    /// Resolves file URLs emitted by the native grid drag source back to the
    /// library records. External files deliberately do not match here: they
    /// remain an import drop, never an accidental album assignment.
    func libraryPhotos(matchingDroppedFileURLs urls: [URL]) -> [Photo] {
        let paths = Set(urls.map { $0.standardizedFileURL.path })
        return allPhotos.filter { paths.contains($0.fileURL.standardizedFileURL.path) }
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
            photos: selectedPhotosInVisible,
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
        guard !actionablePhotos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return false }
        let photoIDs = Set(actionablePhotos.map(\.id))
        let albumID = album.id
        let albumName = album.name
        let container = modelContext.container
        let apply: @MainActor (Bool, Folder?) -> Bool = { [weak self] membership, newAlbum in
            guard let self else { return false }
            do {
                let memberships = try PhotoAlbumMembershipService.setMembership(
                    photoIDs: photoIDs, albumID: albumID,
                    shouldBelong: membership, in: container, inserting: newAlbum
                )
                self.replaceAlbumMemberships(memberships)
                if clearsSelection {
                    self.selection = .empty
                } else {
                    self.reconcileSelectionToVisiblePhotos()
                }
                return true
            } catch {
                self.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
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
        undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: photoIDs,
            undo: { apply(!shouldBelong, nil) },
            redo: { apply(shouldBelong, nil) }
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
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
            albumIndex.albumIDsByPhotoID[photo.id, default: []].contains(album.id) != shouldBelong
        }
    }
}
