import AppKit

@MainActor
final class NativePhotoCollectionItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("NativePhotoCollectionItem")

    struct Configuration {
        let cornerRadius: CGFloat
        let showFilename: Bool
        let thumbnailCacheQuality: ThumbnailCacheQuality
        let thumbnailRefreshToken: UInt
        let isUnavailable: Bool
        let contextMenuActions: NativePhotoContextMenuActions
        let onOpen: (Photo) -> Void
        let onRelink: (Photo) -> Void
    }

    private let thumbnailCanvasView = NativePhotoThumbnailCanvasView()
    private let thumbnailView = NSImageView()
    private let filenameLabel = NativePhotoCellLabel(labelWithString: "")
    private var ratingButtons: [NSButton] = []
    private let colorLabelButton = NSButton()
    private let badgeLabel = NSTextField(labelWithString: "")
    private let focusRingView = NativePhotoStateOverlayView()
    private var imageTask: Task<Void, Never>?
    private var hoverWarmupTask: Task<Void, Never>?
    private(set) var photo: Photo?
    private(set) var configuration: Configuration?
    private var renderedState: NativePhotoCellRenderedState?
    private var isShowingPlaceholder = true
    private var isKeyboardFocused = false
    private var isHovered = false

    var representedPhotoID: UUID? { photo?.id }

    /// 缩略图此刻显示的那份位图。占位符阶段返回 nil：把通用占位图标
    /// 放大成整屏大图，比不做转场更糟。
    var displayedThumbnailImage: NSImage? {
        isShowingPlaceholder ? nil : thumbnailView.image
    }

    /// 该位图在屏幕上的矩形。用 image view 而不是 cell：cell 还包含文件名、
    /// 角标和间距，照着 cell 飞会在起点就多出一圈留白。
    func thumbnailScreenRect() -> CGRect? {
        guard displayedThumbnailImage != nil, let window = view.window else { return nil }
        return window.convertToScreen(thumbnailView.convert(thumbnailView.bounds, to: nil))
    }

    var thumbnailCornerRadius: CGFloat { configuration?.cornerRadius ?? 0 }
    // NSCollectionView asks its item controller for the label of the automatic
    // item AX group. Supplying that label here lets the root view stay ignored.
    @objc var accessibilityLabel: String? { photo?.filename }
    @objc var accessibilityValue: Any? { accessibilityMetadata?.value }
    @objc var accessibilityHelp: String? { accessibilityMetadata?.help }
    @objc var isAccessibilitySelected: Bool { isSelected }

    private var accessibilityMetadata: NativePhotoCellAccessibilityMetadata? {
        guard let photo, let configuration else { return nil }
        return NativePhotoCellAccessibilityMetadata(
            filename: photo.filename,
            width: photo.width,
            height: photo.height,
            rating: photo.rating,
            colorLabel: photo.colorLabel,
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable,
            mediaKind: LibraryMediaKind.candidate(for: photo.fileURL)
        )
    }

    override func loadView() {
        view = NativePhotoCollectionItemView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let rootView = view as? NativePhotoCollectionItemView else { return }

        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.imageAlignment = .alignCenter
        thumbnailView.wantsLayer = true
        thumbnailView.layer?.masksToBounds = true

        focusRingView.wantsLayer = true
        focusRingView.layer?.backgroundColor = NSColor.clear.cgColor
        focusRingView.isHidden = true

        filenameLabel.lineBreakMode = .byTruncatingMiddle
        filenameLabel.alignment = .center
        filenameLabel.font = NSFont.preferredFont(forTextStyle: .body)
        filenameLabel.textColor = .secondaryLabelColor
        for value in 1...5 {
            let button = NSButton()
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.tag = value
            button.target = self
            button.action = #selector(selectRating(_:))
            ratingButtons.append(button)
        }
        colorLabelButton.isBordered = false
        colorLabelButton.imagePosition = .imageOnly
        colorLabelButton.target = self
        colorLabelButton.action = #selector(showColorLabelMenu(_:))
        colorLabelButton.setAccessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))

        // NSCollectionViewItem uses these standard outlets to build native
        // drag image components. The preview follows the real photo frame and
        // optional filename instead of snapshotting custom cell chrome.
        imageView = thumbnailView
        textField = filenameLabel

        badgeLabel.alignment = .right
        badgeLabel.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        badgeLabel.textColor = .white
        badgeLabel.wantsLayer = true
        badgeLabel.layer?.cornerRadius = 8
        badgeLabel.isHidden = true

        rootView.addSubview(thumbnailCanvasView)
        thumbnailCanvasView.addSubview(thumbnailView)
        thumbnailCanvasView.addSubview(focusRingView)
        thumbnailCanvasView.addSubview(badgeLabel)
        rootView.addSubview(filenameLabel)
        ratingButtons.forEach { rootView.addSubview($0) }
        rootView.addSubview(colorLabelButton)
        rootView.onHoverChanged = { [weak self] isHovered in
            self?.setHovered(isHovered)
        }
        rootView.onEffectiveAppearanceChanged = { [weak self] in
            self?.updateSelectionAppearance()
        }
        let menuProvider = { [weak self] in self?.makeContextMenu() }
        // The photo image is the actual hit-tested subview. Keep the same
        // provider on the root and canvas so a right click works anywhere in
        // the cell, including the filename below the thumbnail.
        rootView.menuProvider = menuProvider
        thumbnailCanvasView.menuProvider = menuProvider
        thumbnailCanvasView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            thumbnailCanvasView.topAnchor.constraint(equalTo: rootView.topAnchor),
            thumbnailCanvasView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            thumbnailCanvasView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            thumbnailCanvasView.heightAnchor.constraint(equalTo: thumbnailCanvasView.widthAnchor)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutPhotoContent()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        hoverWarmupTask?.cancel()
        hoverWarmupTask = nil
        imageTask = nil
        photo = nil
        configuration = nil
        renderedState = nil
        representedObject = nil
        thumbnailView.image = nil
        thumbnailView.layer?.borderWidth = 0
        thumbnailView.alphaValue = 1
        focusRingView.isHidden = true
        isKeyboardFocused = false
        isHovered = false
        isShowingPlaceholder = true
        badgeLabel.isHidden = true
        colorLabelButton.image = nil
        if let rootView = view as? NativePhotoCollectionItemView {
            rootView.setAccessibilityIdentifier(nil)
            rootView.setAccessibilityLabel(nil)
            rootView.setAccessibilityValue(nil)
            rootView.setAccessibilityHelp(nil)
            rootView.setAccessibilitySelected(false)
        }
        layoutPhotoContent()
    }

    func apply(photo: Photo, configuration: Configuration) {
        let newRenderedState = NativePhotoCellRenderedState(
            photo: photo,
            configuration: configuration
        )
        let imageRequestChanged = renderedState?.thumbnailRequestIdentity != newRenderedState.thumbnailRequestIdentity
        let visibleContentChanged = renderedState != newRenderedState
        self.photo = photo
        self.configuration = configuration
        representedObject = photo.id

        // SwiftData updates that only affect another presentation (for
        // example a tag or sidebar count) can rebuild the grid's value map.
        // Keep the current callbacks, but do not rewrite labels, badges, AX
        // values or frames when this on-screen cell has not actually changed.
        guard visibleContentChanged else { return }
        renderedState = newRenderedState
        if let rootView = view as? NativePhotoCollectionItemView {
            // NSCollectionView already exposes an accessibility group for each
            // item. Do not force the root view to become a second AX element.
            rootView.setAccessibilityRole(.group)
            rootView.setAccessibilityIdentifier("photoCell-\(photo.id.uuidString)")
            rootView.setAccessibilityLabel(photo.filename)
        }
        filenameLabel.stringValue = configuration.showFilename ? photo.filename : ""
        filenameLabel.isHidden = !configuration.showFilename
        filenameLabel.setAccessibilityIdentifier("photoFilename-\(photo.id.uuidString)")
        colorLabelButton.setAccessibilityIdentifier("photoColorLabel-\(photo.id.uuidString)")
        updateRatingButtons(photo)
        updateColorLabelImage(photo.colorLabel)
        updateBadge()
        updateSelectionAppearance()
        updateAccessibilityMetadata()

        guard imageRequestChanged else { return }
        imageTask?.cancel()
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)

        if let kind = LibraryMediaKind.candidate(for: url), kind == .video || kind == .audio || kind == .document {
            thumbnailView.image = NSImage(systemSymbolName: kind == .video ? "film" : (kind == .audio ? "waveform" : "doc.text"), accessibilityDescription: nil)
            isShowingPlaceholder = true
            layoutPhotoContent()
            if kind == .video {
                imageTask = Task { [weak self] in
                    let image = await VideoThumbnailGenerator.image(at: url, maxPixelSize: maxPixelSize)
                    guard !Task.isCancelled, self?.photo?.id == photoID, let image else { return }
                    self?.thumbnailView.image = image
                    self?.isShowingPlaceholder = false
                    self?.layoutPhotoContent()
                }
            } else {
                imageTask = nil
            }
            return
        }

        // A split-view transition can make AppKit recycle otherwise unchanged
        // visible items while their frames are being recomputed. Restore an
        // already-decoded thumbnail synchronously so the cell never renders a
        // placeholder frame between reuse and the async task's next turn.
        if let cachedImage = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            thumbnailView.image = cachedImage
            isShowingPlaceholder = false
            layoutPhotoContent()
            imageTask = nil
            return
        }

        // A lower-resolution cache entry is still the same photograph. Show
        // it while the exact rendition is promoted rather than flashing the
        // generic image icon between page switches or cache-size changes.
        if let preview = ThumbnailCache.shared.bestAvailablePreview(
            url: url,
            targetPixelSize: maxPixelSize
        ) {
            thumbnailView.image = preview
            isShowingPlaceholder = false
        } else {
            isShowingPlaceholder = true
            thumbnailView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        }
        layoutPhotoContent()
        imageTask = Task { [weak self] in
            let image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled,
                  self?.photo?.id == photoID else { return }
            self?.thumbnailView.image = image
            self?.isShowingPlaceholder = image == nil
            self?.layoutPhotoContent()
        }
    }

    override var isSelected: Bool {
        didSet {
            updateSelectionAppearance()
            updateAccessibilityMetadata()
        }
    }

    func setKeyboardFocused(_ focused: Bool) {
        guard isKeyboardFocused != focused else { return }
        isKeyboardFocused = focused
        updateSelectionAppearance()
        updateAccessibilityMetadata()
        layoutPhotoContent()
    }

    private func setHovered(_ hovered: Bool) {
        guard isHovered != hovered else { return }
        isHovered = hovered
        updateSelectionAppearance()
        hoverWarmupTask?.cancel()
        guard hovered, let url = photo?.fileURL,
              LibraryMediaKind.candidate(for: url) == .image else { return }
        hoverWarmupTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
    }

    @objc func accessibilityPerformPress() -> Bool {
        guard let photo, let configuration else { return false }
        configuration.onOpen(photo)
        return true
    }

    private func updateBadge() {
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

    private func updateColorLabelImage(_ value: String?) {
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

    @objc private func showColorLabelMenu(_ sender: NSButton) {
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

    private func updateRatingButtons(_ photo: Photo) {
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

    @objc private func selectRating(_ sender: NSButton) {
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

    private func updateSelectionAppearance() {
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
    }

    private func updateAccessibilityMetadata() {
        guard let rootView = view as? NativePhotoCollectionItemView,
              let metadata = accessibilityMetadata else { return }
        // NSCollectionView owns the public item AX group. Mirroring metadata on
        // its root view keeps AppKit's synthesized group and test clients in sync.
        rootView.setAccessibilityValue(metadata.value)
        rootView.setAccessibilityHelp(metadata.help)
        rootView.setAccessibilitySelected(metadata.isSelected)
    }

    private func layoutPhotoContent() {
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
        let metadataWidth = min(canvasBounds.width, 110)
        let metadataX = canvasBounds.midX - metadataWidth / 2
        colorLabelButton.frame = CGRect(x: metadataX, y: metadataFrames.rating.minY,
            width: 18, height: metadataFrames.rating.height)
        // Keep the five targets compact even when the thumbnail is wide.
        let ratingWidth = min(18, max(0, metadataWidth - 20) / 5)
        let ratingX = metadataX + metadataWidth - 5 * ratingWidth
        for (index, button) in ratingButtons.enumerated() {
            button.frame = CGRect(x: ratingX + CGFloat(index) * ratingWidth,
                y: metadataFrames.rating.minY, width: ratingWidth, height: metadataFrames.rating.height)
        }
        filenameLabel.frame = CGRect(x: canvasBounds.minX, y: metadataFrames.filename.minY,
            width: canvasBounds.width, height: 20)
        let requestedRadius = configuration?.cornerRadius ?? 8
        let effectiveRadius = max(0, min(requestedRadius, min(imageFrame.width, imageFrame.height) / 2))
        thumbnailView.layer?.cornerRadius = effectiveRadius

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

        guard !badgeLabel.isHidden else { return }
        badgeLabel.sizeToFit()
        let badgeInset: CGFloat = 6
        badgeLabel.frame.origin = CGPoint(
            x: max(imageFrame.minX, imageFrame.maxX - badgeLabel.frame.width - badgeInset),
            y: imageFrame.minY + badgeInset
        )
    }
}
