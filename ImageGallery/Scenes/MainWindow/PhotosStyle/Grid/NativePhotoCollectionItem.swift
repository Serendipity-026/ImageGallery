import AppKit

@MainActor
final class NativePhotoCollectionItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("NativePhotoCollectionItem")

    struct Configuration {
        let cornerRadius: CGFloat
        let showFilename: Bool
        let showRatingBadge: Bool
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
    private let badgeLabel = NSTextField(labelWithString: "")
    private let focusRingView = NativePhotoStateOverlayView()
    private var imageTask: Task<Void, Never>?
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
            isFavorite: photo.isFavoriteComputed,
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable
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
        filenameLabel.font = NSFont.preferredFont(forTextStyle: .caption1)
        filenameLabel.textColor = .secondaryLabelColor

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
        filenameLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            thumbnailCanvasView.topAnchor.constraint(equalTo: rootView.topAnchor),
            thumbnailCanvasView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            thumbnailCanvasView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            thumbnailCanvasView.heightAnchor.constraint(equalTo: thumbnailCanvasView.widthAnchor),
            filenameLabel.topAnchor.constraint(equalTo: thumbnailCanvasView.bottomAnchor, constant: 4),
            filenameLabel.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            filenameLabel.trailingAnchor.constraint(equalTo: rootView.trailingAnchor)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutPhotoContent()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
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
        updateBadge()
        updateSelectionAppearance()
        updateAccessibilityMetadata()

        guard imageRequestChanged else { return }
        imageTask?.cancel()
        let photoID = photo.id
        let url = photo.fileURL
        let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(quality: configuration.thumbnailCacheQuality)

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
        } else if configuration.showRatingBadge, photo.isFavorite || photo.rating > 0 {
            let favorite = photo.isFavorite ? " ♥" : ""
            let rating = photo.rating > 1 ? " ★ \(photo.rating)" : (photo.rating == 1 ? " ★" : "")
            badgeLabel.stringValue = "\(favorite)\(rating) "
            applyBadgeAppearance(
                backgroundColor: .black.withAlphaComponent(
                    increaseContrastOverride ? 0.78 : 0.55
                )
            )
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
        layoutPhotoContent()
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
