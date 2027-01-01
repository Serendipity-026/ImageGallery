//
//  NativePhotoCollectionItem+Metadata.swift
//  ImageGallery
//
//  Inline rating and color-label popups for the AppKit grid cell. Badge and
//  rating rendering lives in `NativePhotoCellMetadataPresenter`.
//

import AppKit

extension NativePhotoCollectionItem {
    @objc func showColorLabelMenu(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.prepareSelection(photo)
        let menu = PhotoColorLabelMenu.makeMenu(
            selection: actions.commonSelectionColorLabel(),
            target: self,
            action: #selector(selectColorLabel(_:))
        )
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func selectColorLabel(_ sender: NSMenuItem) {
        let chosen = sender.representedObject as? String
        configuration?.contextMenuActions.setSelectionColorLabel(sender.state == .on ? nil : chosen)
    }

    // Only presentation shared by different files survives reuse. Identifiers
    // and labels containing a filename always follow the newly bound item.
    struct RatingPresentation: Equatable {
        let rating: Int
        let scope: BatchRatingScope?
        let increasedContrast: Bool
    }

    @objc func showRatingMenu(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.prepareSelection(photo)
        let current = actions.commonSelectionRating()
        let menu = NSMenu()
        let none = NSMenuItem(
            title: Copy.Feedback.detailNoRating,
            action: #selector(selectCompactRating(_:)),
            keyEquivalent: ""
        )
        none.tag = 0
        none.target = self
        none.state = current == 0 ? .on : .off
        menu.addItem(none)
        for value in 1...5 {
            let item = NSMenuItem(
                title: Copy.Navigation.ratingStars(value),
                action: #selector(selectCompactRating(_:)),
                keyEquivalent: ""
            )
            if value == current { item.title = Copy.Navigation.ratingStars(value) + " · " + String(localized: "photoRatingClearHint", defaultValue: "清除评分") }
            item.tag = value
            item.target = self
            item.state = photo.rating == value ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func selectCompactRating(_ sender: NSMenuItem) {
        guard let photo else { return }
        configuration?.contextMenuActions.toggleStar(sender.tag, on: photo)
    }

    @objc func selectRating(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.toggleStar(sender.tag, on: photo)
    }
}
