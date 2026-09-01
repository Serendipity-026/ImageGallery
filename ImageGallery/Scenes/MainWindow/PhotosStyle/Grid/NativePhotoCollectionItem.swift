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
    private let filenameLabel = NSTextField(labelWithString: "")
    private let badgeLabel = NSTextField(labelWithString: "")
    private let focusRingView = NativePhotoStateOverlayView()
    private let selectionBadgeView = NSImageView()
    private var imageTask: Task<Void, Never>?
    private(set) var photo: Photo?
    private(set) var configuration: Configuration?
    private var renderedState: NativePhotoCellRenderedState?
    private var isShowingPlaceholder = true
    private var isKeyboardFocused = false

    var representedPhotoID: UUID? { photo?.id }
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

        selectionBadgeView.image = NSImage(
            systemSymbolName: "checkmark.circle.fill",
            accessibilityDescription: nil
        )
        selectionBadgeView.contentTintColor = .controlAccentColor
        selectionBadgeView.symbolConfiguration = NSImage.SymbolConfiguration(
            pointSize: 18,
            weight: .semibold
        )
        selectionBadgeView.wantsLayer = true
        selectionBadgeView.layer?.shadowColor = NSColor.black.cgColor
        selectionBadgeView.layer?.shadowOpacity = 0.28
        selectionBadgeView.layer?.shadowRadius = 1
        selectionBadgeView.layer?.shadowOffset = CGSize(width: 0, height: -1)
        selectionBadgeView.isHidden = true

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
        badgeLabel.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        badgeLabel.layer?.cornerRadius = 8
        badgeLabel.isHidden = true

        rootView.addSubview(thumbnailCanvasView)
        thumbnailCanvasView.addSubview(thumbnailView)
        thumbnailCanvasView.addSubview(focusRingView)
        thumbnailCanvasView.addSubview(selectionBadgeView)
        thumbnailCanvasView.addSubview(badgeLabel)
        rootView.addSubview(filenameLabel)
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
        selectionBadgeView.isHidden = true
        isKeyboardFocused = false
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

        isShowingPlaceholder = true
        thumbnailView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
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

    @objc func accessibilityPerformPress() -> Bool {
        guard let photo, let configuration else { return false }
        configuration.onOpen(photo)
        return true
    }

    private func updateBadge() {
        guard let photo, let configuration else { return }
        if configuration.isUnavailable {
            badgeLabel.stringValue = " ⚠ "
            badgeLabel.layer?.backgroundColor = NSColor.systemOrange.cgColor
            badgeLabel.isHidden = false
        } else if configuration.showRatingBadge, photo.isFavorite || photo.rating > 0 {
            let favorite = photo.isFavorite ? " ♥" : ""
            let rating = photo.rating > 1 ? " ★ \(photo.rating)" : (photo.rating == 1 ? " ★" : "")
            badgeLabel.stringValue = "\(favorite)\(rating) "
            badgeLabel.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
            badgeLabel.isHidden = false
        } else {
            badgeLabel.isHidden = true
        }
        layoutPhotoContent()
    }

    private func updateSelectionAppearance() {
        guard let configuration else { return }
        let state = NativePhotoCellVisualState(
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable,
            prefersIncreasedContrast: increaseContrastOverride
        )
        thumbnailView.layer?.borderColor = NSColor.controlAccentColor.cgColor
        thumbnailView.layer?.borderWidth = state.selectionBorderWidth
        thumbnailView.alphaValue = state.imageAlpha
        selectionBadgeView.isHidden = !state.showsSelectionBadge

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
            focusRingView.layer?.borderColor = NSColor.selectedControlTextColor.cgColor
        }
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

        let selectionBadgeSize: CGFloat = 22
        selectionBadgeView.frame = CGRect(
            x: imageFrame.minX + 6,
            y: imageFrame.minY + 6,
            width: selectionBadgeSize,
            height: selectionBadgeSize
        )

        guard !badgeLabel.isHidden else { return }
        badgeLabel.sizeToFit()
        let badgeInset: CGFloat = 6
        badgeLabel.frame.origin = CGPoint(
            x: max(imageFrame.minX, imageFrame.maxX - badgeLabel.frame.width - badgeInset),
            y: imageFrame.minY + badgeInset
        )
    }
}
