import AppKit

/// Selection treatment, accessibility mirroring, and subview layout for the
/// AppKit grid cell.
extension NativePhotoCollectionItem {

    func updateSelectionAppearance() {
        guard let configuration else { return }
        let state = NativePhotoCellVisualState(
            isSelected: isSelected,
            isHovered: isHovered,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable,
            prefersIncreasedContrast: increaseContrastOverride
        )
        // Selection and the live marquee paint the same neutral highlight, so
        // the ring also follows the window appearance instead of the system
        // accent tint.
        let isDarkAppearance = view.effectiveAppearance
            .bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        CATransaction.begin()
        CATransaction.setDisableActions(reduceMotionOverride)
        CATransaction.setAnimationDuration(Animations.selectionFeedbackDuration)
        thumbnailView.layer?.borderColor = state.isSelected
            ? NativePhotoGridHighlightStyle.color(isDarkAppearance: isDarkAppearance).cgColor
            : NSColor.separatorColor.withAlphaComponent(0.72).cgColor
        thumbnailView.layer?.borderWidth = state.thumbnailBorderWidth
        thumbnailView.alphaValue = state.imageAlpha

        switch state.focusTreatment {
        case .none:
            focusRingView.isHidden = true
        case .systemOuterRing:
            focusRingView.isHidden = false
            focusRingView.layer?.borderWidth = state.focusBorderWidth
            focusRingView.layer?.borderColor = NSColor.keyboardFocusIndicatorColor.cgColor
        case .selectedInnerContrastRing:
            focusRingView.isHidden = false
            focusRingView.layer?.borderWidth = state.focusBorderWidth
            focusRingView.layer?.borderColor = NativePhotoGridHighlightStyle
                .focusContrastColor(isDarkAppearance: isDarkAppearance).cgColor
        }
        CATransaction.commit()
        updateHoverLift(animated: true)
    }

    func updateAccessibilityMetadata() {
        guard let rootView = view as? NativePhotoCollectionItemView,
              let metadata = accessibilityMetadata else { return }
        // NSCollectionView owns the public item AX group. Mirroring metadata on
        // its root view keeps AppKit's synthesized group and test clients in sync.
        rootView.setAccessibilityValue(metadata.value)
        rootView.setAccessibilityHelp(metadata.help)
        rootView.setAccessibilitySelected(metadata.isSelected)
    }

    func layoutPhotoContent() {
        let canvasBounds = thumbnailCanvasView.bounds
        guard canvasBounds.width > 0, canvasBounds.height > 0 else { return }
        let imageFrame: CGRect
        if isShowingPlaceholder {
            imageFrame = canvasBounds
        } else {
            imageFrame = NativePhotoContentGeometry.fittedRect(
                imageSize: thumbnailView.image?.size ?? .zero,
                in: canvasBounds
            )
        }

        thumbnailView.frame = imageFrame
        let metadataFrames = NativePhotoContentGeometry.metadataFrames(
            imageFrame: canvasBounds, showsRating: true
        )
        // 五颗星按 18pt 节奏紧排（视觉上比 24pt 疏排紧凑得多），加色标
        // 18pt 共 108pt，110pt 的最小单元格也放得下。是否显示五颗星只看
        // 当前卡片宽度够不够，与缩略图档位无关。
        let ratingPitch: CGFloat = 18
        let colorLabelWidth: CGFloat = 18
        // 色标与五颗星之间只留 4pt：140pt 的旧上限会把两者拉开 32pt，
        // 在网格里看起来像两个互不相关的控件。
        let metadataWidth = min(canvasBounds.width, colorLabelWidth + 4 + 5 * ratingPitch)
        let metadataX = canvasBounds.midX - metadataWidth / 2
        let metadataTop = metadataFrames.rating.minY
        let metadataHeight = metadataFrames.rating.height
        colorLabelButton.frame = CGRect(x: metadataX, y: metadataTop,
            width: colorLabelWidth, height: metadataHeight)
        let availableRatingWidth = max(0, metadataWidth - colorLabelWidth)
        let usesCompactRating = availableRatingWidth < 5 * ratingPitch
        let ratingWidth = ratingPitch
        if usesCompactRating {
            let compactWidth = min(46, max(ratingPitch, metadataWidth - colorLabelWidth))
            ratingCompactButton.frame = CGRect(x: metadataX + metadataWidth - compactWidth,
                y: metadataTop, width: compactWidth, height: metadataHeight)
        } else {
            let ratingX = metadataX + metadataWidth - 5 * ratingWidth
            for (index, button) in ratingButtons.enumerated() {
                button.frame = CGRect(x: ratingX + CGFloat(index) * ratingWidth,
                    y: metadataTop, width: ratingWidth, height: metadataHeight)
            }
        }

        // Empty rating dots and the empty colour swatch are affordances, not
        // content: at rest they read as five ellipsis dots plus a checkbox on
        // every cell. Show populated values always, and reveal empty ones only
        // while the cell is hovered, keyboard-focused, or selected.
        let showsRatingMetadata = (photo?.rating ?? 0) > 0
            || isHovered || isKeyboardFocused || isSelected
        let showsColorMetadata = photo?.colorLabel != nil
            || isHovered || isKeyboardFocused || isSelected
        colorLabelButton.isHidden = !showsColorMetadata
        if usesCompactRating {
            ratingCompactButton.isHidden = !showsRatingMetadata
            ratingButtons.forEach { $0.isHidden = true }
        } else {
            ratingCompactButton.isHidden = true
            ratingButtons.forEach { $0.isHidden = !showsRatingMetadata }
        }
        filenameLabel.frame = CGRect(x: canvasBounds.minX, y: metadataFrames.filename.minY,
            width: canvasBounds.width, height: 20)
        let requestedRadius = configuration?.cornerRadius ?? 8
        let effectiveRadius = max(0, min(requestedRadius, min(imageFrame.width, imageFrame.height) / 2))
        thumbnailView.layer?.cornerRadius = effectiveRadius

        hoverCaptionContainer.frame = imageFrame
        hoverCaptionContainer.layer?.cornerRadius = effectiveRadius
        hoverCaptionContainer.layer?.masksToBounds = true
        let captionBounds = hoverCaptionContainer.bounds
        hoverScrimView.frame = captionBounds
        let captionInset: CGFloat = 10
        let captionHeight: CGFloat = 16
        let captionWidth = max(0, captionBounds.width - captionInset * 2)
        hoverCaptionLabel.frame = CGRect(
            x: captionInset,
            y: max(6, captionBounds.height - captionHeight - 10),
            width: captionWidth,
            height: captionHeight
        )
        hoverCaptionLabel.isHidden = captionWidth < 32

        let visualState = NativePhotoCellVisualState(
            isSelected: isSelected,
            isHovered: isHovered,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration?.isUnavailable ?? false,
            prefersIncreasedContrast: increaseContrastOverride
        )
        switch visualState.focusTreatment {
        case .none:
            break
        case .systemOuterRing:
            focusRingView.frame = imageFrame
            focusRingView.layer?.cornerRadius = effectiveRadius
        case .selectedInnerContrastRing:
            let inset: CGFloat = 3
            focusRingView.frame = imageFrame.insetBy(dx: inset, dy: inset)
            focusRingView.layer?.cornerRadius = max(0, effectiveRadius - inset)
        }

        guard !badgeView.isHidden else { return }
        let badgeSize = badgeView.sizeThatFits()
        let badgeInset: CGFloat = 6
        badgeView.frame = CGRect(
            x: max(imageFrame.minX, imageFrame.maxX - badgeSize.width - badgeInset),
            y: imageFrame.minY + badgeInset,
            width: badgeSize.width,
            height: badgeSize.height
        )
    }

    /// Hover is a light "pick the photo up" affordance: the whole thumbnail
    /// canvas moves 2pt, and a filename caption fades up from its bottom edge
    /// only when the permanent filename is off. Selection suppresses the lift
    /// so the selected cell never shifts under the pointer.
    func updateHoverPresentation(animated: Bool) {
        updateHoverLift(animated: animated)
        updateHoverCaption(animated: animated)
    }

    private func updateHoverLift(animated: Bool) {
        guard let layer = thumbnailCanvasView.layer else { return }
        let shouldLift = isHovered && !isSelected && !reduceMotionOverride
        let target = shouldLift
            ? CATransform3DMakeTranslation(0, -2, 0)
            : CATransform3DIdentity
        guard !CATransform3DEqualToTransform(layer.transform, target) else { return }

        let duration: TimeInterval = animated && !reduceMotionOverride ? 0.12 : 0
        guard duration > 0 else {
            layer.removeAnimation(forKey: "hoverLift")
            layer.transform = target
            return
        }
        let animation = CABasicAnimation(keyPath: "transform")
        animation.fromValue = NSValue(caTransform3D: layer.presentation()?.transform ?? layer.transform)
        animation.toValue = NSValue(caTransform3D: target)
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.transform = target
        layer.add(animation, forKey: "hoverLift")
    }

    private func updateHoverCaption(animated: Bool) {
        guard let configuration, photo != nil, let layer = hoverCaptionContainer.layer else { return }
        let shouldShow = isHovered
            && !configuration.showFilename
            && !hoverCaptionLabel.isHidden
        if shouldShow { hoverCaptionContainer.isHidden = false }

        let targetAlpha: CGFloat = shouldShow ? 1 : 0
        let targetTransform = shouldShow
            ? CATransform3DIdentity
            : CATransform3DMakeTranslation(0, -6, 0)
        let duration: TimeInterval = animated && !reduceMotionOverride ? 0.12 : 0

        guard duration > 0 else {
            layer.removeAnimation(forKey: "hoverCaptionOpacity")
            layer.removeAnimation(forKey: "hoverCaptionTransform")
            hoverCaptionContainer.alphaValue = targetAlpha
            layer.transform = targetTransform
            if !shouldShow { hoverCaptionContainer.isHidden = true }
            return
        }

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = layer.presentation()?.opacity ?? layer.opacity
        opacity.toValue = Float(targetAlpha)
        opacity.duration = duration
        opacity.timingFunction = CAMediaTimingFunction(name: .easeOut)
        hoverCaptionContainer.alphaValue = targetAlpha
        layer.add(opacity, forKey: "hoverCaptionOpacity")

        let transform = CABasicAnimation(keyPath: "transform")
        transform.fromValue = NSValue(caTransform3D: layer.presentation()?.transform ?? layer.transform)
        transform.toValue = NSValue(caTransform3D: targetTransform)
        transform.duration = duration
        transform.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.transform = targetTransform
        layer.add(transform, forKey: "hoverCaptionTransform")
    }
}
