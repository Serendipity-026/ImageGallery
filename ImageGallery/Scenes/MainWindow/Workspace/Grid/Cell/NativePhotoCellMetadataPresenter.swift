//
//  NativePhotoCellMetadataPresenter.swift
//  ImageGallery
//
//  Badge, color-label, and rating presentation for one AppKit grid cell.
//  Reach it through `item.metadataPresenter`.
//

import AppKit

@MainActor
struct NativePhotoCellMetadataPresenter {
    let item: NativePhotoCollectionItem

    func updateBadge() {
        item.badgeView.showsPlay = false
        guard item.photo != nil, let configuration = item.configuration else { return }
        if configuration.isUnavailable {
            // The missing-file warning is a health signal, not a kind badge;
            // keep it visible even when kind badges are turned off.
            item.badgeView.text = "⚠"
            applyBadgeAppearance(backgroundColor: .systemOrange)
            item.badgeView.isHidden = false
        } else if !configuration.showKindBadges {
            item.badgeView.isHidden = true
        } else if let kind = item.mediaKind, configuration.showImageKindBadges || kind != .image {
            // Images carry no kind badge by default: the thumbnail already
            // states the type, and repeating it adds noise across a screen.
            // Video, audio, documents, and web links keep their badge.
            if item.isPlayableCell, let cover = item.videoPreview?.cover ?? item.thumbnailView.image,
               let duration = item.mediaPreview.mediaDuration(of: cover) {
                item.badgeView.showsPlay = item.mediaPreviewTime == nil
                item.badgeView.text = item.mediaPreviewTime.map { MediaPlaybackTime.previewLabel($0, duration: duration) }
                    ?? MediaPlaybackTime.durationLabel(duration) ?? kind.sidebarTitle
            } else {
                item.badgeView.text = kind.sidebarTitle
            }
            applyBadgeAppearance(backgroundColor: NSColor.black.withAlphaComponent(0.68))
            item.badgeView.isHidden = false
        } else {
            item.badgeView.isHidden = true
        }
        item.layoutPhotoContent()
        if item.isPlayableCell { item.updateAccessibilityMetadata() }
    }

    func updateColorLabelImage(_ value: String?) {
        // An unlabeled photo draws an empty swatch whose border matches the
        // secondary text/unrated dot; the list cell shares these parameters
        // so both views stay consistent.
        item.colorLabelButton.image = PhotoColorLabelPresentation.swatch(
            for: value,
            dimension: 14,
            border: InkPalette.secondaryNSColor,
            borderWidth: 1.5,
            showsEmptyFill: false
        )
        item.colorLabelButton.setAccessibilityValue(PhotoColorLabelPresentation.name(for: value))
    }

    func updateRatingButtons(_ photo: NativePhotoCellRenderedState, id: String) {
        let rating = max(0, min(photo.rating, 5))
        let scope = photo.batchScope
        let next = NativePhotoCollectionItem.RatingPresentation(
            rating: rating,
            scope: scope,
            increasedContrast: photo.prefersIncreasedContrast
        )
        let changed = item.ratingPresentation != next
        item.ratingPresentation = next
        item.ratingCompactButton.setAccessibilityIdentifier("photoRatingCompact-\(id)")
        if changed { updateCompactRating(rating, scope: scope) }
        item.colorLabelButton.setAccessibilityHelp(scope?.selectionLabel)
        item.colorLabelButton.toolTip = scope?.selectionLabel
        for button in item.ratingButtons {
            let choice = RatingChoice(current: rating, star: button.tag)
            if changed {
                // Unrated stays a filled dot in the product language,
                // but 4pt is invisible on the canvas so it grows to 7pt.
                let config = NSImage.SymbolConfiguration(pointSize: choice.filled ? 11 : 7, weight: .regular)
                button.image = NSImage(systemSymbolName: choice.symbol, accessibilityDescription: nil)?
                    .withSymbolConfiguration(config)
                button.contentTintColor = choice.filled ? InkPalette.primaryNSColor : InkPalette.secondaryNSColor
            }
            button.setAccessibilityIdentifier("photoRating-\(id)-\(button.tag)")
            let accessibilityLabel = choice.clears
                ? String(format: String(localized: "photoRatingClearLabel", defaultValue: "清除 %@ 的评分"), photo.filename)
                : String(format: String(localized: "photoRatingSetLabel", defaultValue: "%@ 设为 %ld 星"), photo.filename, button.tag)
            let groupLabel = scope?.label(for: button.tag)
            button.setAccessibilityLabel(groupLabel ?? accessibilityLabel)
            guard changed else { continue }
            button.setAccessibilityValue(choice.filled ? String(localized: "photoRatingSelected", defaultValue: "已评到此星级") : String(localized: "photoRatingUnselected", defaultValue: "未评到此星级"))
            button.toolTip = groupLabel ?? (choice.clears
                ? String(localized: "photoRatingClearHint", defaultValue: "清除评分")
                : String(format: String(localized: "photoRatingSetHint", defaultValue: "设为 %ld 星"), button.tag))
            button.setAccessibilityHelp(button.toolTip)
        }
    }

    /// Compact narrow-cell state: the title shows the rating, or gray
    /// text when the photo is unrated.
    private func updateCompactRating(_ rating: Int, scope: BatchRatingScope?) {
        let title = rating == 0
            ? String(localized: "photoRatingNoneShort", defaultValue: "未评")
            : "\(rating)★"
        let color: NSColor = rating == 0 ? InkPalette.secondaryNSColor : InkPalette.primaryNSColor
        item.ratingCompactButton.attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: color
            ]
        )
        item.ratingCompactButton.setAccessibilityLabel(String(localized: "photoRatingCompactLabel", defaultValue: "评分"))
        item.ratingCompactButton.setAccessibilityValue(
            rating == 0
                ? String(localized: "photoRatingUnrated", defaultValue: "未评分")
                : String(format: String(localized: "photoRatingValueFormat", defaultValue: "%ld 星"), rating)
        )
        let hint = scope?.selectionLabel
            ?? String(localized: "photoRatingCompactHint", defaultValue: "选择评分")
        item.ratingCompactButton.setAccessibilityHelp(hint)
        item.ratingCompactButton.toolTip = hint
    }

    private func applyBadgeAppearance(backgroundColor: NSColor) {
        item.badgeView.fillColor = backgroundColor
        // A fixed light rim keeps the capsule legible on dark thumbnails;
        // without it the translucent fill disappears and the label floats.
        item.badgeView.borderColor = increaseContrastOverride
            ? NSColor.white.withAlphaComponent(0.9)
            : NSColor.white.withAlphaComponent(0.28)
    }
}

extension NativePhotoCollectionItem {
    /// Badge and rating presentation bound to this cell.
    var metadataPresenter: NativePhotoCellMetadataPresenter { NativePhotoCellMetadataPresenter(item: self) }
}
