import AppKit

extension NativePhotoCollectionItem {
    func makeContextMenu() -> NSMenu? {
        guard let photo, let configuration else { return nil }
        let actions = configuration.contextMenuActions
        actions.prepareSelection(photo)

        let menu = NSMenu()
        menu.addItem(menuItem(Copy.contextMenuOpen, symbol: "arrow.up.forward.app", action: #selector(openPhoto(_:))))

        let isSelectionFavorited = actions.isSelectionFavorited()
        let favoriteTitle = isSelectionFavorited ? Copy.contextMenuUnfavorite : Copy.contextMenuFavorite
        menu.addItem(menuItem(
            favoriteTitle,
            symbol: NativePhotoContextMenuFavoritePresentation.symbolName(isFavorite: isSelectionFavorited),
            action: #selector(toggleFavorite(_:))
        ))
        menu.addItem(ratingMenuItem(selectedRating: actions.commonSelectionRating()))
        menu.addItem(.separator())

        menu.addItem(rotateMenuItem())
        menu.addItem(menuItem(Copy.contextMenuShare, symbol: "square.and.arrow.up", action: #selector(sharePhoto(_:))))
        menu.addItem(albumMenuItem(albums: actions.albums))
        menu.addItem(tagMenuItem(tags: actions.tags))
        if actions.canSetSelectionAsAlbumCover() {
            menu.addItem(menuItem(
                String(localized: "albumSetCustomCover", defaultValue: "设为相簿封面"),
                symbol: "photo.on.rectangle.angled",
                action: #selector(setAsAlbumCover(_:))
            ))
        }
        menu.addItem(.separator())

        menu.addItem(menuItem(Copy.adjustCaptureDate, symbol: "calendar.badge.clock", action: #selector(adjustCaptureDate(_:))))
        menu.addItem(menuItem(Copy.contextMenuShowInfo, symbol: "info.circle", action: #selector(showInfo(_:))))
        menu.addItem(menuItem(Copy.revealInFinder, symbol: "folder", action: #selector(revealInFinder(_:))))
        if configuration.isUnavailable {
            menu.addItem(menuItem(Copy.relinkOriginalPhoto, symbol: "arrow.triangle.2.circlepath", action: #selector(relinkPhoto(_:))))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem(Copy.delete, symbol: "trash", action: #selector(deletePhoto(_:))))
        return menu
    }

    private func menuItem(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    private func ratingMenuItem(selectedRating: Int?) -> NSMenuItem {
        let parent = menuItem(Copy.ratingCategory, symbol: "star", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.ratingCategory)
        for rating in 0...5 {
            let title = rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating)
            let symbol = rating == 0 ? "star.slash" : "star"
            let item = menuItem(title, symbol: symbol, action: #selector(setRating(_:)))
            item.tag = rating
            item.state = selectedRating == rating ? .on : .off
            submenu.addItem(item)
        }
        parent.submenu = submenu
        return parent
    }

    private func rotateMenuItem() -> NSMenuItem {
        let parent = menuItem(Copy.contextMenuRotateSubmenu, symbol: "rotate.right", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.contextMenuRotateSubmenu)
        submenu.addItem(menuItem(Copy.contextMenuRotateLeft, symbol: "rotate.left", action: #selector(rotateLeft(_:))))
        submenu.addItem(menuItem(Copy.contextMenuRotateRight, symbol: "rotate.right", action: #selector(rotateRight(_:))))
        parent.submenu = submenu
        return parent
    }

    private func albumMenuItem(albums: [NativePhotoContextMenuAlbum]) -> NSMenuItem {
        let parent = menuItem(Copy.addToAlbum, symbol: "rectangle.stack.badge.plus", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.addToAlbum)
        for album in albums {
            let item = menuItem(album.name, symbol: album.iconName, action: #selector(toggleAlbumMembership(_:)))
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
        let parent = menuItem(Copy.addTag, symbol: "tag", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.addTag)
        for tag in tags {
            let item = menuItem(tag.name, symbol: "tag", action: #selector(toggleTagMembership(_:)))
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

    @objc private func ignoreMenuAction(_ sender: Any?) {}

    @objc private func openPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onOpen(photo)
    }

    @objc private func toggleFavorite(_ sender: Any?) {
        configuration?.contextMenuActions.favoriteSelection()
    }

    @objc private func setRating(_ sender: NSMenuItem) {
        configuration?.contextMenuActions.setSelectionRating(sender.tag)
    }

    @objc private func rotateLeft(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionLeft()
    }

    @objc private func rotateRight(_ sender: Any?) {
        configuration?.contextMenuActions.rotateSelectionRight()
    }

    @objc private func sharePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.shareSelection()
    }

    @objc private func toggleAlbumMembership(_ sender: NSMenuItem) {
        guard let rawID = sender.representedObject as? String,
              let folderID = UUID(uuidString: rawID) else { return }
        configuration?.contextMenuActions.setSelectionAlbumMembership(folderID, sender.state != .on)
    }

    @objc private func toggleTagMembership(_ sender: NSMenuItem) {
        guard let rawID = sender.representedObject as? String,
              let tagID = UUID(uuidString: rawID) else { return }
        configuration?.contextMenuActions.setSelectionTagMembership(tagID, sender.state != .on)
    }

    @objc private func showInfo(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.showInfo(photo)
    }

    @objc private func setAsAlbumCover(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.setSelectionAsAlbumCover(photo)
    }

    @objc private func adjustCaptureDate(_ sender: Any?) {
        configuration?.contextMenuActions.adjustCaptureDate()
    }

    @objc private func revealInFinder(_ sender: Any?) {
        configuration?.contextMenuActions.revealSelectionInFinder()
    }

    @objc private func relinkPhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.onRelink(photo)
    }

    @objc private func deletePhoto(_ sender: Any?) {
        configuration?.contextMenuActions.deleteSelection()
    }
}

nonisolated enum NativePhotoContextMenuFavoritePresentation {
    static func symbolName(isFavorite: Bool) -> String {
        isFavorite ? "heart.fill" : "heart"
    }
}
