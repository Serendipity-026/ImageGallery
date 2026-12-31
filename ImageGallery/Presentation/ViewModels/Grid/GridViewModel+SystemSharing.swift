//
//  GridViewModel+SystemSharing.swift
//  ImageGallery
//

import AppKit
import UniformTypeIdentifiers

extension GridViewModel {
    func copyToPasteboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let urls: [URL]
        if !selection.selectedIDs.isEmpty {
            urls = selectedPhotosInVisible.map(\.fileURL)
        } else if let photo = singleSelectedPhoto {
            urls = [photo.fileURL]
        } else {
            return
        }
        let items: [NSPasteboardItem] = urls.map { url in
            let item = NSPasteboardItem()
            item.setString(url.absoluteString, forType: .fileURL)
            if let uti = UTType(filenameExtension: url.pathExtension.lowercased()),
               uti.conforms(to: .image) {
                item.setString(url.absoluteString, forType: NSPasteboard.PasteboardType(uti.identifier))
            }
            return item
        }
        pasteboard.writeObjects(items)
    }

    func shareSelectedURLs() -> [URL] {
        if !selection.selectedIDs.isEmpty {
            return selectedPhotosInVisible.map(\.fileURL)
        }
        if let photo = singleSelectedPhoto {
            return [photo.fileURL]
        }
        dependencies.actions.enqueueToast(Copy.Library.toastSelectShareFirst, .info, .normal, nil)
        return []
    }
}
