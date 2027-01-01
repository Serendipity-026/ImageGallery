//
//  NativePhotoCollectionItem+ContextMenu.swift
//  ImageGallery
//
//  Action selectors for the cell context menu. Menu assembly lives in
//  `NativePhotoCellContextMenu`.
//

import AppKit

extension NativePhotoCollectionItem {
    func makeContextMenu() -> NSMenu? {
        contextMenuBuilder.makeMenu()
    }

    @objc func ignoreMenuAction(_ sender: Any?) {}

    @objc func setContextColorLabel(_ sender: NSMenuItem) {
        let value = sender.representedObject as? String
        configuration?.contextMenuActions.setSelectionColorLabel(sender.state == .on ? nil : value)
    }

    @objc func openPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onOpen(photo)
    }

    @objc func renamePhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.renamePhoto(photo)
    }

    @objc func setRating(_ sender: NSMenuItem) {
        configuration?.contextMenuActions.setSelectionRating(sender.tag)
    }

    @objc func rotateLeft(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionLeft()
    }

    @objc func rotateRight(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionRight()
    }

    @objc func sharePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.shareSelection()
    }

    @objc func toggleAlbumMembership(_ sender: NSMenuItem) {
        guard let rawID = sender.representedObject as? String,
              let folderID = UUID(uuidString: rawID) else { return }
        configuration?.contextMenuActions.setSelectionAlbumMembership(folderID, sender.state != .on)
    }

    @objc func toggleTagMembership(_ sender: NSMenuItem) {
        guard let rawID = sender.representedObject as? String,
              let tagID = UUID(uuidString: rawID) else { return }
        configuration?.contextMenuActions.setSelectionTagMembership(tagID, sender.state != .on)
    }

    @objc func showInfo(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.showInfo(photo)
    }

    @objc func setAsAlbumCover(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.setSelectionAsAlbumCover(photo)
    }

    @objc func adjustCaptureDate(_ sender: Any?) {
        configuration?.contextMenuActions.adjustCaptureDate()
    }

    @objc func revealInFinder(_ sender: Any?) {
        configuration?.contextMenuActions.revealSelectionInFinder()
    }

    @objc func relinkPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onRelink(photo)
    }

    @objc func deletePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.deleteSelection()
    }
}
