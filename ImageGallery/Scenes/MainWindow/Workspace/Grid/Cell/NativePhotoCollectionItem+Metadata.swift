import AppKit

/// Rating, colour-label, and badge contents for the AppKit grid cell.
extension NativePhotoCollectionItem {

    func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            // The missing-file warning is a health signal, not a kind badge;
            // keep it visible even when kind badges are turned off.
            badgeView.text = "⚠"
            applyBadgeAppearance(backgroundColor: .systemOrange)
            badgeView.isHidden = false
        } else if !configuration.showKindBadges {
            badgeView.isHidden = true
        } else if let kind = LibraryMediaKind.candidate(for: photo.fileURL), configuration.showImageKindBadges || kind != .image {
            // 图片默认不挂「图片」标签：缩略图本身已经说明了类型，一屏十几张
            // 重复标签只会增加噪音。视频/音频/文档/网页仍然保留角标。
            badgeView.text = kind.sidebarTitle
            applyBadgeAppearance(backgroundColor: NSColor.black.withAlphaComponent(0.68))
            badgeView.isHidden = false
        } else {
            badgeView.isHidden = true
        }
        layoutPhotoContent()
    }

    func updateColorLabelImage(_ value: String?) {
        // 未设色标只画空心方框，描边用与次级文字/未评分圆点同一档灰；
        // 列表的同一格也走这套参数，两个视图看起来才一致。
        colorLabelButton.image = PhotoColorLabelPresentation.swatch(
            for: value,
            dimension: 14,
            border: InkPalette.secondaryNSColor,
            borderWidth: 1.5,
            showsEmptyFill: false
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
            let choice = RatingChoice(current: rating, star: button.tag)
            // 未评仍是实心点（产品语言），但 4pt 在画布上不可见，放大到 7pt。
            let config = NSImage.SymbolConfiguration(pointSize: choice.filled ? 11 : 7, weight: .regular)
            button.image = NSImage(systemSymbolName: choice.symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
            button.contentTintColor = choice.filled ? InkPalette.primaryNSColor : InkPalette.secondaryNSColor
            button.setAccessibilityIdentifier("photoRating-\(photo.id.uuidString)-\(button.tag)")
            let accessibilityLabel = choice.clears
                ? String(format: String(localized: "photoRatingClearLabel", defaultValue: "清除 %@ 的评级"), photo.filename)
                : String(format: String(localized: "photoRatingSetLabel", defaultValue: "%@ 设为 %ld 星"), photo.filename, button.tag)
            button.setAccessibilityLabel(accessibilityLabel)
            button.setAccessibilityValue(choice.filled ? String(localized: "photoRatingSelected", defaultValue: "已评到此星级") : String(localized: "photoRatingUnselected", defaultValue: "未评到此星级"))
            button.toolTip = choice.clears
                ? String(localized: "photoRatingClearHint", defaultValue: "清除评级")
                : String(format: String(localized: "photoRatingSetHint", defaultValue: "设为 %ld 星"), button.tag)
            button.setAccessibilityHelp(button.toolTip)
        }
    }

    /// 窄格紧凑态：标题显示当前星级，「未评」时为灰字。
    func updateCompactRating(_ photo: Photo) {
        let rating = max(0, min(photo.rating, 5))
        let title = rating == 0
            ? String(localized: "photoRatingNoneShort", defaultValue: "未评")
            : "\(rating)★"
        let color: NSColor = rating == 0 ? InkPalette.secondaryNSColor : InkPalette.primaryNSColor
        ratingCompactButton.attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: color
            ]
        )
        ratingCompactButton.setAccessibilityIdentifier("photoRatingCompact-\(photo.id.uuidString)")
        ratingCompactButton.setAccessibilityLabel(String(localized: "photoRatingCompactLabel", defaultValue: "评分"))
        ratingCompactButton.setAccessibilityValue(
            rating == 0
                ? String(localized: "photoRatingUnrated", defaultValue: "未评分")
                : String(format: String(localized: "photoRatingValueFormat", defaultValue: "%ld 星"), rating)
        )
        ratingCompactButton.setAccessibilityHelp(String(localized: "photoRatingCompactHint", defaultValue: "选择评分"))
        ratingCompactButton.toolTip = String(localized: "photoRatingCompactHint", defaultValue: "选择评分")
    }

    @objc func showRatingMenu(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        actions.prepareSelection(photo)
        let menu = NSMenu()
        let none = NSMenuItem(
            title: Copy.detailNoRating,
            action: #selector(selectCompactRating(_:)),
            keyEquivalent: ""
        )
        none.tag = 0
        none.target = self
        none.state = photo.rating == 0 ? .on : .off
        menu.addItem(none)
        for value in 1...5 {
            let item = NSMenuItem(
                title: Copy.ratingStars(value),
                action: #selector(selectCompactRating(_:)),
                keyEquivalent: ""
            )
            if value == photo.rating { item.title = Copy.ratingStars(value) + " · " + String(localized: "photoRatingClearHint", defaultValue: "清除评级") }
            item.tag = value
            item.target = self
            item.state = photo.rating == value ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func selectCompactRating(_ sender: NSMenuItem) {
        guard let photo else { return }
        let choice = RatingChoice(current: photo.rating, star: sender.tag)
        configuration?.contextMenuActions.setSelectionRating(choice.next)
    }

    @objc func selectRating(_ sender: NSButton) {
        guard let photo, let actions = configuration?.contextMenuActions else { return }
        let rating = RatingChoice(current: photo.rating, star: sender.tag).next
        actions.prepareSelection(photo)
        actions.setSelectionRating(rating)
    }

    private func applyBadgeAppearance(backgroundColor: NSColor) {
        badgeView.fillColor = backgroundColor
        // A fixed light rim keeps the capsule legible on dark thumbnails;
        // without it the translucent fill disappears and the label floats.
        badgeView.borderColor = increaseContrastOverride
            ? NSColor.white.withAlphaComponent(0.9)
            : NSColor.white.withAlphaComponent(0.28)
    }
}
