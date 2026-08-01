//
//  GridViewModel+FolderOperations.swift
//  ImageGallery
//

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
                self?.selection = .empty
            },
            undo: { [weak self] in
                for (photo, oldFolder) in zip(photosToMove, oldFolders) {
                    photo.folder = oldFolder
                }
                self?.invalidatePhotoData()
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

    private func changeAlbumMembership(
        photos: [Photo],
        album: Folder,
        shouldBelong: Bool
    ) {
        guard !photos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let albumsByID = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0) })
        let apply: @MainActor (Bool) -> Bool = { [weak self] membership in
            guard let self else { return false }
            do {
                if membership {
                    _ = try PhotoAlbumMembershipService.add(
                        photos,
                        to: album,
                        memberships: &self.albumMemberships,
                        in: modelContext
                    )
                } else {
                    _ = try PhotoAlbumMembershipService.remove(
                        photos,
                        from: album,
                        memberships: &self.albumMemberships,
                        albumsByID: albumsByID,
                        in: modelContext
                    )
                }
                self.replaceAlbumMemberships(self.albumMemberships)
                self.selection = .empty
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
        undoManager.registerUndoOnlyResult(
            description: "\(verb) \(album.name)",
            undo: { apply(!shouldBelong) },
            redo: { apply(shouldBelong) }
        )
        _ = apply(shouldBelong)
    }
}
