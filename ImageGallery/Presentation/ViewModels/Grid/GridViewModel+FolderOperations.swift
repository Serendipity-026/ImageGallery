//
//  GridViewModel+FolderOperations.swift
//  ImageGallery
//
//  Compatibility surface for album and folder membership operations. The
//  implementation lives in `GridAlbumCoordinator`.
//

import SwiftData
import SwiftUI

extension GridViewModel {
    /// Album and folder membership operations bound to this model.
    var albumCoordinator: GridAlbumCoordinator { GridAlbumCoordinator(grid: self) }

    func beginProjectCreation(parentID: UUID? = nil) {
        albumCoordinator.beginProjectCreation(parentID: parentID)
    }

    func batchMove(to folder: Folder?) { albumCoordinator.batchMove(to: folder) }

    func batchAdd(to album: Folder) { albumCoordinator.batchAdd(to: album) }

    func batchRemove(from album: Folder) { albumCoordinator.batchRemove(from: album) }

    func setAlbumMembership(for photos: [Photo], album: Folder, shouldBelong: Bool) {
        albumCoordinator.setAlbumMembership(for: photos, album: album, shouldBelong: shouldBelong)
    }

    func actionableSelectedPhotoCount(forAddingTo album: Folder) -> Int {
        albumCoordinator.actionableSelectedPhotoCount(forAddingTo: album)
    }

    func libraryPhotos(matchingDroppedFileURLs urls: [URL]) -> [Photo] {
        albumCoordinator.libraryPhotos(matchingDroppedFileURLs: urls)
    }

    @discardableResult
    func addDroppedPhotos(_ urls: [URL], to album: Folder) -> Bool {
        albumCoordinator.addDroppedPhotos(urls, to: album)
    }

    func batchSetAlbumMembership(_ album: Folder, shouldBelong: Bool) {
        albumCoordinator.batchSetAlbumMembership(album, shouldBelong: shouldBelong)
    }

    func createAlbum(_ album: Folder, including photos: [Photo]) -> Bool {
        albumCoordinator.createAlbum(album, including: photos)
    }
}
