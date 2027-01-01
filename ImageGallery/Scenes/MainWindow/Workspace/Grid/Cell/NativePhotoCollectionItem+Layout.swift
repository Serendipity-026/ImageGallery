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
        // Release the previous ring immediately so fast arrow repeats and
        // marquee reversals never leave a trail of apparently selected cells.
        CATransaction.setDisableActions(reduceMotionOverride || !isSelected)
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
        hoverAnimator.updateLift(animated: true)
    }

    func updateAccessibilityMetadata() {
        guard let rootView = view as? NativePhotoCollectionItemView,
              let metadata = accessibilityMetadata else { return }
        // NSCollectionView owns the public item AX group. Mirroring metadata on
        // its root view keeps AppKit's synthesized group and test clients in sync.
        rootView.setAccessibilityValue(isPlayableCell ? accessibilityValue : metadata.value)
        rootView.setAccessibilityHelp(metadata.help)
        rootView.setAccessibilitySelected(metadata.isSelected)
    }

    struct LayoutInputs: Equatable {
        let bounds: CGRect
        let imageSize: CGSize
        let radius: CGFloat
        let focusedSelection: Bool?
        let badge: String?
        let showsPlay: Bool
        let timedMedia: Bool
    }

    func layoutPhotoContent() {
        let canvasBounds = thumbnailCanvasView.bounds
        guard canvasBounds.width > 0, canvasBounds.height > 0 else { return }
        let requestedRadius = configuration?.cornerRadius ?? 8
        let timedMedia = isPlayableCell && configuration?.isUnavailable == false
        let inputs = LayoutInputs(
            bounds: canvasBounds, imageSize: displayedThumbnailImage?.size ?? .zero,
            radius: requestedRadius, focusedSelection: isKeyboardFocused ? isSelected : nil,
            badge: badgeView.isHidden ? nil : badgeView.text,
            showsPlay: badgeView.showsPlay, timedMedia: timedMedia
        )
        guard inputs != lastLayout else { return }
        lastLayout = inputs
        let work = PerformanceMetricsRecorder.shared.beginGridWork()
        defer { PerformanceMetricsRecorder.shared.endInterval(work, name: "GridCellLayout") }
        let imageFrame: CGRect
        if isShowingPlaceholder {
            imageFrame = canvasBounds
        } else {
            imageFrame = NativePhotoContentGeometry.fittedRect(
                imageSize: inputs.imageSize,
                in: canvasBounds
            )
        }

        thumbnailView.frame = imageFrame
        let metadataFrames = NativePhotoContentGeometry.metadataFrames(
            imageFrame: canvasBounds, showsRating: true
        )
        let controls = NativePhotoContentGeometry.controlFrames(in: metadataFrames.rating)
        colorLabelButton.frame = controls.label
        ratingCompactButton.isHidden = !controls.compact
        ratingButtons.forEach { $0.isHidden = controls.compact }
        if controls.compact {
            ratingCompactButton.frame = controls.rating
        } else {
            let pitch = NativePhotoContentGeometry.ratingPitch
            for (index, button) in ratingButtons.enumerated() {
                button.frame = CGRect(
                    x: controls.rating.minX + CGFloat(index) * pitch, y: controls.rating.minY,
                    width: pitch, height: controls.rating.height
                )
            }
        }
        filenameLabel.frame = CGRect(x: canvasBounds.minX, y: metadataFrames.filename.minY,
            width: canvasBounds.width, height: 20)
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
            let inset = NativePhotoContentGeometry.focusInset(in: imageFrame)
            focusRingView.frame = imageFrame.insetBy(dx: inset, dy: inset)
            focusRingView.layer?.cornerRadius = max(0, effectiveRadius - inset)
        }

        guard !badgeView.isHidden else { return }
        var badgeSize = badgeView.sizeThatFits()
        if badgeSize.width > imageFrame.width, badgeView.showsPlay {
            badgeView.showsPlay = false
            badgeSize = badgeView.sizeThatFits()
        }
        let badgeInset: CGFloat = 6
        badgeView.frame = CGRect(
            x: max(0, min(max(imageFrame.minX, imageFrame.maxX - badgeSize.width - badgeInset), canvasBounds.width - badgeSize.width)),
            y: timedMedia ? max(imageFrame.minY, imageFrame.maxY - badgeSize.height - badgeInset)
                     : imageFrame.minY + badgeInset,
            width: badgeSize.width,
            height: badgeSize.height
        )
    }
}
