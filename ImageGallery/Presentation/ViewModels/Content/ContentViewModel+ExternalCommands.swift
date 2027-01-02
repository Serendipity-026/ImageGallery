//
//  ContentViewModel+ExternalCommands.swift
//  ImageGallery
//

import Foundation
import os

extension ContentViewModel {
    func handleExternalCommand(_ request: ExternalCommandRequest) {
        switch request {
        case .openManagedFile(let url):
            PendingPhotoOpenRequestStore.clear()
            if !grid.openRecentPhoto(at: url) {
                enqueueToast(Copy.Action.pendingPhotoNotFound, type: .warning)
                Logger.app.warning("External open URL did not match a managed photo")
            }

        case .selectPhoto(let id):
            PendingPhotoOpenRequestStore.clear()
            if let photo = grid.allPhotos.first(where: { $0.id == id }) {
                grid.selection = grid.selection.selectingSingle(photo.id)
            } else {
                enqueueToast(Copy.Action.pendingPhotoNotFound, type: .warning)
            }

        case .importFiles(let urls):
            guard !urls.isEmpty else { return }
            importVM.runImportWithDuplicateCheck(urls: urls)

        case .importWebImages(let requests, let id):
            importVM.webImport.importWebImages(requests, sessionID: id)

        case .importWebPage(let request, let id):
            importVM.webImport.importWebPage(request, sessionID: id)

        case .search(let query):
            grid.setSearchTextImmediately(query)
            Logger.app.info("External search query applied")

        case .createFolder(let name):
            if !sidebarEditor.createFolderFromName(name) {
                Logger.app.error("External create-folder request failed")
            }

        case .addTag(let name):
            let count = grid.metadataEditor.batchAddTag(name)
            Logger.app.info("External add-tag request updated \(count, privacy: .public) photos")

        case .setRating(let rating):
            grid.metadataEditor.batchSetRating(rating)
        }
    }
}
