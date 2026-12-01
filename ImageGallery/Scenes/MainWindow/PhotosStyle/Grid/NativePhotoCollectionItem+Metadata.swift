import AppKit

/// Rating, colour-label, and badge contents for the AppKit grid cell.
extension NativePhotoCollectionItem {

    func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            badgeLabel.stringValue = " ⚠ "
            applyBadgeAppearance(backgroundColor: .systemOrange)
            badgeLabel.isHidden = false
        } else if let kind = LibraryMediaKind.candidate(for: photo.fileURL),
                  kind == .video || kind == .document {
            badgeLabel.stringValue = "  \(kind.sidebarTitle)  "
            applyBadgeAppearance(backgroundColor: NSColor.black.withAlphaComponent(0.68))
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
        layoutPhotoContent()
    }

    func updateColorLabelImage(_ value: String?) {
        colorLabelButton.image = PhotoColorLabelPresentation.swatch(
            for: value,
            dimension: 14,
            border: .secondaryLabelColor
        )
        colorLabelButton.setAccessibilityValue(PhotoColorLabelPresentation.name(for: value))
    }

    @objc func showColorLabelMenu(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.prepareSelection(photo)
        let menu = PhotoColorLabelMenu.makeMenu(
            selection: .shared(photo.colorLabel),
            target: self,
            action: #selector(selectColorLabel(_:))
        )
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func selectColorLabel(_ sender: NSMenuItem) {
        let chosen = sender.representedObject as? String
        configuration?.contextMenuActions.setSelectionColorLabel(chosen == photo?.colorLabel ? nil : chosen)
    }

    func updateRatingButtons(_ photo: Photo) {
        let rating = max(0, min(photo.rating, 5))
        for button in ratingButtons {
            let filled = button.tag <= rating
            let config = NSImage.SymbolConfiguration(pointSize: filled ? 11 : 4, weight: .regular)
            button.image = NSImage(systemSymbolName: filled ? "star.fill" : "circle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
            button.contentTintColor = filled ? .labelColor : .secondaryLabelColor
            button.setAccessibilityIdentifier("photoRating-\(photo.id.uuidString)-\(button.tag)")
            let accessibilityLabel = button.tag == rating
                ? String(format: String(localized: "photoRatingClearLabel", defaultValue: "清除 %@ 的评级"), photo.filename)
                : String(format: String(localized: "photoRatingSetLabel", defaultValue: "%@ 设为 %ld 星"), photo.filename, button.tag)
            button.setAccessibilityLabel(accessibilityLabel)
            button.setAccessibilityValue(filled ? String(localized: "photoRatingSelected", defaultValue: "已评到此星级") : String(localized: "photoRatingUnselected", defaultValue: "未评到此星级"))
            button.toolTip = button.tag == rating
                ? String(localized: "photoRatingClearHint", defaultValue: "清除评级")
                : String(format: String(localized: "photoRatingSetHint", defaultValue: "设为 %ld 星"), button.tag)
            button.setAccessibilityHelp(button.toolTip)
        }
    }

    @objc func selectRating(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        let rating = photo.rating == sender.tag ? 0 : sender.tag
        actions.prepareSelection(photo)
        actions.setSelectionRating(rating)
    }

    private func applyBadgeAppearance(backgroundColor: NSColor) {
        badgeLabel.layer?.backgroundColor = backgroundColor.cgColor
        badgeLabel.layer?.borderColor = increaseContrastOverride
            ? NSColor.white.withAlphaComponent(0.9).cgColor
            : NSColor.clear.cgColor
        badgeLabel.layer?.borderWidth = increaseContrastOverride ? BorderWidth.standard : 0
    }
}
