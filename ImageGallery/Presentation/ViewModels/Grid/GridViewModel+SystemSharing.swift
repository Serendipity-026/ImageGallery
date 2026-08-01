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
        dependencies.actions.enqueueToast(Copy.copiedToPasteboard(urls.count), .success, .normal, nil)
    }

    func shareSelectedURLs() -> [URL] {
        if !selection.selectedIDs.isEmpty {
            return selectedPhotosInVisible.map(\.fileURL)
        }
        if let photo = singleSelectedPhoto {
            return [photo.fileURL]
        }
        dependencies.actions.enqueueToast(Copy.toastSelectShareFirst, .info, .normal, nil)
        return []
    }
}
