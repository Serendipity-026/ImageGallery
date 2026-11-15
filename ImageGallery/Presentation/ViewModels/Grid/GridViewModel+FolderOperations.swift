//
//  GridViewModel+FolderOperations.swift
//  ImageGallery
//

import SwiftData
import SwiftUI

extension GridViewModel {
    func batchMove(to folder: Folder?) {
        let photosToMove = selectedPhotosInVisible
        guard !photosToMove.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let oldFolders = photosToMove.map { $0.folder }
        let count = photosToMove.count
        let folderName = folder?.name ?? Copy.folderNameUnfiledFallback

        undoManager.registerAction(
            description: Copy.undoMoveToFolder(count, folderName: folderName),
            affectedPhotoIDs: Set(photosToMove.map(\.id)),
            action: { [weak self] in
                for photo in photosToMove { photo.folder = folder }
                self?.invalidatePhotoData()
                modelContext.saveWithLog { [weak self] error in
                    self?.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
                        operation: .assign,
                        folderName: folder?.name ?? Copy.folderNameUnfiledFallback,
                        underlying: error
                    ))
                }
                self?.reconcileSelectionToVisiblePhotos()
            },
            undo: { [weak self] in
                for (photo, oldFolder) in zip(photosToMove, oldFolders) {
                    photo.folder = oldFolder
                }
                self?.invalidatePhotoData()
                self?.reconcileSelectionToVisiblePhotos()
                modelContext.saveWithLog { [weak self] error in
                    self?.dependencies.actions.presentError(GalleryError.photoFolderMoveFailed(
                        operation: .assign,
                        folderName: nil,
                        underlying: error
                    ))
                }
                _ = self
            },
            coalesceId: "move"
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.toastMovedToFolder(count, folderName: folderName),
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

    private func changeAlbumMembership(
        photos: [Photo],
        album: Folder,
        shouldBelong: Bool,
        clearsSelection: Bool = false
    ) {
        let actionablePhotos = actionableAlbumMembershipPhotos(photos, album: album, shouldBelong: shouldBelong)
        guard !actionablePhotos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let photoIDs = Set(actionablePhotos.map(\.id))
        let albumID = album.id
        let container = modelContext.container
        let apply: @MainActor (Bool) -> Bool = { [weak self] membership in
            guard let self else { return false }
            do {
                let memberships = try PhotoAlbumMembershipService.setMembership(
                    photoIDs: photoIDs, albumID: albumID,
                    shouldBelong: membership, in: container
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
                    folderName: album.name,
                    underlying: error
                ))
                return false
            }
        }

        let verb = shouldBelong ? Copy.addToAlbum : Copy.removeFromFolder
        let description = "\(verb) \(album.name)"
        guard apply(shouldBelong) else { return }
        undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: photoIDs,
            undo: { apply(!shouldBelong) },
            redo: { apply(shouldBelong) }
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.toastAlbumMembership(actionablePhotos.count, albumName: album.name, isAdded: shouldBelong),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.albumMembership:\(album.id)"
        )
    }

    private func actionableAlbumMembershipPhotos(
        _ photos: [Photo],
        album: Folder,
        shouldBelong: Bool
    ) -> [Photo] {
        photos.filter { photo in
            albumIDsByPhotoID[photo.id, default: []].contains(album.id) != shouldBelong
        }
    }
}
