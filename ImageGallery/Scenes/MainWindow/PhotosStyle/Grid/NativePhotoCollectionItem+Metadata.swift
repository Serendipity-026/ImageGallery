import AppKit

/// Rating, colour-label, and badge contents for the AppKit grid cell.
extension NativePhotoCollectionItem {

    func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            badgeLabel.stringValue = " ⚠ "
            applyBadgeAppearance(backgroundColor: .systemOrange)
            badgeLabel.isHidden = false
        } else if LibraryMediaKind.candidate(for: photo.fileURL) == .video {
            badgeLabel.stringValue = "  \(LibraryMediaKind.video.sidebarTitle)  "
            applyBadgeAppearance(backgroundColor: NSColor.black.withAlphaComponent(0.68))
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
        layoutPhotoContent()
    }

    func updateColorLabelImage(_ value: String?) {
        let fill = PhotoColorLabelPresentation.colors.first(where: { $0.0 == value })?.2 ?? .white
        let image = NSImage(size: NSSize(width: 14, height: 14))
        image.lockFocus()
        let rect = NSRect(x: 1, y: 1, width: 12, height: 12)
        fill.setFill(); rect.fill()
        NSColor.secondaryLabelColor.setStroke()
        NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5)).stroke()
        image.unlockFocus()
        colorLabelButton.image = image
        let label = PhotoColorLabelPresentation.name(for: value)
        colorLabelButton.setAccessibilityValue(label)
    }

    @objc func showColorLabelMenu(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.prepareSelection(photo)
        let menu = NSMenu()
        let none = NSMenuItem(title: String(localized: "colorLabelNone", defaultValue: "无色标"),
                              action: #selector(selectColorLabel(_:)), keyEquivalent: "")
        none.target = self
        none.attributedTitle = colorMenuTitle(none.title, color: .white)
        none.state = photo.colorLabel == nil ? .on : .off
        menu.addItem(none)
        for (value, title, color) in PhotoColorLabelPresentation.colors {
            let item = NSMenuItem(title: title, action: #selector(selectColorLabel(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = value
            item.state = photo.colorLabel == value ? .on : .off
            item.attributedTitle = colorMenuTitle(title, color: color)
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func selectColorLabel(_ sender: NSMenuItem) {
        let chosen = sender.representedObject as? String
        configuration?.contextMenuActions.setSelectionColorLabel(chosen == photo?.colorLabel ? nil : chosen)
    }

    func colorMenuTitle(_ title: String, color: NSColor) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = colorSwatch(color)
        attachment.bounds = NSRect(x: 0, y: -1, width: 12, height: 12)
        let result = NSMutableAttributedString(attachment: attachment)
        result.append(NSAttributedString(string: "  " + title))
        return result
    }

    private func colorSwatch(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 12, height: 12))
        image.lockFocus()
        color.setFill()
        NSRect(x: 1, y: 1, width: 10, height: 10).fill()
        NSColor.separatorColor.setStroke()
        NSBezierPath(rect: NSRect(x: 1.5, y: 1.5, width: 9, height: 9)).stroke()
        image.unlockFocus()
        image.isTemplate = false
        return image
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
