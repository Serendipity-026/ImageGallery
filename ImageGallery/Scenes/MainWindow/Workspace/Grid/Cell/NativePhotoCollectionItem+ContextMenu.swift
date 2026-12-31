import AppKit

extension NativePhotoCollectionItem {
    func makeContextMenu() -> NSMenu? {
        guard let photo, let configuration else { return nil }
        let actions = configuration.contextMenuActions
        actions.prepareSelection(photo)

        let menu = NSMenu()
        menu.addItem(menuItem(Copy.Navigation.contextMenuOpen, symbol: "arrow.up.forward.app", action: #selector(openPhoto(_:))))

        menu.addItem(menuItem(Copy.Navigation.renamePhotoTitle, symbol: "pencil", action: #selector(renamePhoto(_:))))
        menu.addItem(ratingMenuItem(selectedRating: actions.commonSelectionRating()))
        menu.addItem(colorLabelMenuItem(selection: actions.commonSelectionColorLabel()))
        menu.addItem(.separator())

        let kind = LibraryMediaKind.candidate(for: photo.fileURL)
        if kind == .image {
            menu.addItem(rotateMenuItem())
        }
        menu.addItem(menuItem(Copy.Navigation.contextMenuShare, symbol: "square.and.arrow.up", action: #selector(sharePhoto(_:))))
        menu.addItem(albumMenuItem(albums: actions.albums))
        menu.addItem(tagMenuItem(tags: actions.tags))
        if actions.canSetSelectionAsAlbumCover() {
            menu.addItem(menuItem(
                String(localized: "albumSetCustomCover", defaultValue: "设为项目封面"),
                symbol: "photo.on.rectangle.angled",
                action: #selector(setAsAlbumCover(_:))
            ))
        }
        menu.addItem(.separator())

        menu.addItem(menuItem(Copy.Detail.adjustCaptureDate, symbol: "calendar.badge.clock", action: #selector(adjustCaptureDate(_:))))
        if LibraryMediaKind.isRenderableInViewer(photo.fileURL) {
            menu.addItem(menuItem(Copy.Navigation.contextMenuShowInfo, symbol: "info.circle", action: #selector(showInfo(_:))))
        }
        menu.addItem(menuItem(Copy.Navigation.revealInFinder, symbol: "folder", action: #selector(revealInFinder(_:))))
        if configuration.isUnavailable {
            menu.addItem(menuItem(Copy.Navigation.relinkOriginalPhoto, symbol: "arrow.triangle.2.circlepath", action: #selector(relinkPhoto(_:))))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem(Copy.Navigation.delete, symbol: "trash", action: #selector(deletePhoto(_:))))
        return menu
    }

    private func menuItem(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    private func ratingMenuItem(selectedRating: Int?) -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.ratingCategory, symbol: "star", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.ratingCategory)
        for rating in 1...5 {
            let item = NSMenuItem(title: Copy.Navigation.ratingStars(rating), action: #selector(setRating(_:)), keyEquivalent: "")
            item.target = self
            item.tag = rating
            item.state = selectedRating == rating ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        let clear = NSMenuItem(title: Copy.Accessibility.toolbarRatingClear, action: #selector(setRating(_:)), keyEquivalent: "")
        clear.target = self
        clear.tag = 0
        submenu.autoenablesItems = false
        clear.isEnabled = selectedRating != 0
        submenu.addItem(clear)
        parent.submenu = submenu
        return parent
    }

    private func rotateMenuItem() -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.contextMenuRotateSubmenu, symbol: "rotate.right", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.contextMenuRotateSubmenu)
        submenu.addItem(menuItem(Copy.Navigation.contextMenuRotateLeft, symbol: "rotate.left", action: #selector(rotateLeft(_:))))
        submenu.addItem(menuItem(Copy.Navigation.contextMenuRotateRight, symbol: "rotate.right", action: #selector(rotateRight(_:))))
        parent.submenu = submenu
        return parent
    }

    private func colorLabelMenuItem(selection: PhotoSelectionColorLabel) -> NSMenuItem {
        let title = String(localized: "colorLabel", defaultValue: "色标")
        let parent = menuItem(title, symbol: "square.fill", action: #selector(ignoreMenuAction(_:)))
        parent.submenu = PhotoColorLabelMenu.makeMenu(
            selection: selection,
            target: self,
            action: #selector(setContextColorLabel(_:))
        )
        return parent
    }

    @objc private func setContextColorLabel(_ sender: NSMenuItem) {
        let value = sender.representedObject as? String
        configuration?.contextMenuActions.setSelectionColorLabel(sender.state == .on ? nil : value)
    }

    private func albumMenuItem(albums: [NativePhotoContextMenuAlbum]) -> NSMenuItem {
        let parent = menuItem(Copy.Navigation.addToAlbum, symbol: "rectangle.stack.badge.plus", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.addToAlbum)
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
        let parent = menuItem(Copy.Navigation.addTag, symbol: "tag", action: #selector(ignoreMenuAction(_:)))
        let submenu = NSMenu(title: Copy.Navigation.addTag)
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

    @objc private func renamePhoto(_ sender: Any?) {
        guard let photo else { return }
        configuration?.contextMenuActions.renamePhoto(photo)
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
