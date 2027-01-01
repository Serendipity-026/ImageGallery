//
//  NativePhotoCellContextMenu.swift
//  ImageGallery
//
//  Builds the context menu for one grid cell. Action selectors stay on
//  `NativePhotoCollectionItem`; this builder only assembles menu items around
//  the item's current photo and configuration.
//

import AppKit

@MainActor
struct NativePhotoCellContextMenu {
    let item: NativePhotoCollectionItem

    func makeMenu() -> NSMenu? {
        guard let photo = item.photo, let configuration = item.configuration else { return nil }
        let actions = configuration.contextMenuActions
        actions.prepareSelection(photo)

        let menu = NSMenu()
        menu.addItem(menuItem(Copy.Navigation.contextMenuOpen, symbol: "arrow.up.forward.app", action: #selector(NativePhotoCollectionItem.openPhoto(_:))))

        menu.addItem(menuItem(Copy.Navigation.renamePhotoTitle, symbol: "pencil", action: #selector(NativePhotoCollectionItem.renamePhoto(_:))))
        menu.addItem(ratingMenuItem(selectedRating: actions.commonSelectionRating()))
        menu.addItem(colorLabelMenuItem(selection: actions.commonSelectionColorLabel()))
        menu.addItem(.separator())

        let kind = LibraryMediaKind.candidate(for: photo.fileURL)
        if kind == .image {
            menu.addItem(rotateMenuItem())
        }
        menu.addItem(menuItem(Copy.Navigation.contextMenuShare, symbol: "square.and.arrow.up", action: #selector(NativePhotoCollectionItem.sharePhoto(_:))))
        menu.addItem(albumMenuItem(albums: actions.albums))
        menu.addItem(tagMenuItem(tags: actions.tags))
        if actions.canSetSelectionAsAlbumCover() {
            menu.addItem(menuItem(
                String(localized: "albumSetCustomCover", defaultValue: "设为项目封面"),
                symbol: "photo.on.rectangle.angled",
                action: #selector(NativePhotoCollectionItem.setAsAlbumCover(_:))
            ))
        }
        menu.addItem(.separator())

        menu.addItem(menuItem(Copy.Detail.adjustCaptureDate, symbol: "calendar.badge.clock", action: #selector(NativePhotoCollectionItem.adjustCaptureDate(_:))))
        if LibraryMediaKind.isRenderableInViewer(photo.fileURL) {
            menu.addItem(menuItem(Copy.Navigation.contextMenuShowInfo, symbol: "info.circle", action: #selector(NativePhotoCollectionItem.showInfo(_:))))
        }
        menu.addItem(menuItem(Copy.Navigation.revealInFinder, symbol: "folder", action: #selector(NativePhotoCollectionItem.revealInFinder(_:))))
        if configuration.isUnavailable {
            menu.addItem(menuItem(Copy.Navigation.relinkOriginalPhoto, symbol: "arrow.triangle.2.circlepath", action: #selector(NativePhotoCollectionItem.relinkPhoto(_:))))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem(Copy.Navigation.delete, symbol: "trash", action: #selector(NativePhotoCollectionItem.deletePhoto(_:))))
        return menu
    }

    private func menuItem(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self.item
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    private func ratingMenuItem(selectedRating: Int?) -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.ratingCategory, symbol: "star", action: #selector(NativePhotoCollectionItem.ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.ratingCategory)
        for rating in 1...5 {
            let item = NSMenuItem(title: Copy.Navigation.ratingStars(rating), action: #selector(NativePhotoCollectionItem.setRating(_:)), keyEquivalent: "")
            item.target = self.item
            item.tag = rating
            item.state = selectedRating == rating ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        let clear = NSMenuItem(title: Copy.Accessibility.toolbarRatingClear, action: #selector(NativePhotoCollectionItem.setRating(_:)), keyEquivalent: "")
        clear.target = self.item
        clear.tag = 0
        submenu.autoenablesItems = false
        clear.isEnabled = selectedRating != 0
        submenu.addItem(clear)
        parent.submenu = submenu
        return parent
    }

    private func rotateMenuItem() -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.contextMenuRotateSubmenu, symbol: "rotate.right", action: #selector(NativePhotoCollectionItem.ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.contextMenuRotateSubmenu)
        submenu.addItem(menuItem(Copy.Navigation.contextMenuRotateLeft, symbol: "rotate.left", action: #selector(NativePhotoCollectionItem.rotateLeft(_:))))
        submenu.addItem(menuItem(Copy.Navigation.contextMenuRotateRight, symbol: "rotate.right", action: #selector(NativePhotoCollectionItem.rotateRight(_:))))
        parent.submenu = submenu
        return parent
    }

    private func colorLabelMenuItem(selection: PhotoSelectionColorLabel) -> NSMenuItem {
        let title = String(localized: "colorLabel", defaultValue: "色标")
        let parent = menuItem(title, symbol: "square.fill", action: #selector(NativePhotoCollectionItem.ignoreMenuAction(_:)))
        parent.submenu = PhotoColorLabelMenu.makeMenu(
            selection: selection,
            target: item,
            action: #selector(NativePhotoCollectionItem.setContextColorLabel(_:))
        )
        return parent
    }

    private func albumMenuItem(albums: [NativePhotoContextMenuAlbum]) -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.addToAlbum, symbol: "rectangle.stack.badge.plus", action: #selector(NativePhotoCollectionItem.ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.addToAlbum)
        for album in albums {
            let item = menuItem(album.name, symbol: album.iconName, action: #selector(NativePhotoCollectionItem.toggleAlbumMembership(_:)))
            item.representedObject = album.id.uuidString
            switch album.membershipState {
            case .none: item.state = .off
            case .some: item.state = .mixed
            case .all: item.state = .on
            }
            submenu.addItem(item)
        }
        parent.submenu = submenu
        return parent
    }

    private func tagMenuItem(tags: [NativePhotoContextMenuTag]) -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.addTag, symbol: "tag", action: #selector(NativePhotoCollectionItem.ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.addTag)
        for tag in tags {
            let item = menuItem(tag.name, symbol: "tag", action: #selector(NativePhotoCollectionItem.toggleTagMembership(_:)))
            item.representedObject = tag.id.uuidString
            switch tag.membershipState {
            case .none: item.state = .off
            case .some: item.state = .mixed
            case .all: item.state = .on
            }
            submenu.addItem(item)
        }
        parent.submenu = submenu
        return parent
    }
}

extension NativePhotoCollectionItem {
    /// Context-menu builder bound to this cell's current photo and configuration.
    var contextMenuBuilder: NativePhotoCellContextMenu { NativePhotoCellContextMenu(item: self) }
}
