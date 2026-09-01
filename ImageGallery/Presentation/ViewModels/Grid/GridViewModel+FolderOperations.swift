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
        clearsSelection: Bool = true
    ) {
        guard !photos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return }
        let albumsByID = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0) })
        let apply: @MainActor (Bool) -> Bool = { [weak self] membership in
            guard let self else { return false }
            do {
                var memberships = try modelContext.fetch(FetchDescriptor<PhotoAlbumMembership>())
                if membership {
                    _ = try PhotoAlbumMembershipService.add(
                        photos,
                        to: album,
                        memberships: &memberships,
                        in: modelContext
                    )
                } else {
                    _ = try PhotoAlbumMembershipService.remove(
                        photos,
                        from: album,
                        memberships: &memberships,
                        albumsByID: albumsByID,
                        in: modelContext
                    )
                }
                self.replaceAlbumMemberships(memberships.map(PhotoAlbumMembershipSnapshot.init(membership:)))
                if clearsSelection {
                    self.selection = .empty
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
        undoManager.registerUndoOnlyResult(
            description: description,
            undo: { apply(!shouldBelong) },
            redo: { apply(shouldBelong) }
        )
        guard apply(shouldBelong) else { return }
        guard photos.count > 1 else { return }
        let manager = undoManager
        dependencies.actions.enqueueToast(
            description,
            .success,
            .normal,
            { [weak manager] in manager?.undo() },
            coalescingKey: "batch.albumMembership:\(album.id)"
        )
    }
}
