import AppKit

@MainActor
final class NativePhotoCollectionItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("NativePhotoCollectionItem")

    struct Configuration {
        let cornerRadius: CGFloat
        let showFilename: Bool
        let showKindBadges: Bool
        let showImageKindBadges: Bool
        let thumbnailCacheQuality: ThumbnailCacheQuality
        let thumbnailRefreshToken: UInt
        let isUnavailable: Bool
        let contextMenuActions: NativePhotoContextMenuActions
        let onOpen: (Photo) -> Void
        let onRelink: (Photo) -> Void
    }

    let thumbnailCanvasView = NativePhotoThumbnailCanvasView()
    let thumbnailView = NSImageView()
    let filenameLabel = NativePhotoCellLabel(labelWithString: "")
    var ratingButtons: [NSButton] = []
    /// 窄格（实际宽度不足 108pt）时替代五颗星的紧凑评分入口：显示「3★」并弹出评分菜单。
    let ratingCompactButton = NSButton()
    let colorLabelButton = NSButton()
    let badgeView = NativePhotoBadgeView()
    let hoverCaptionContainer = NativePhotoHoverCaptionView()
    let hoverScrimView = NativePhotoHoverScrimView()
    let hoverCaptionLabel = NativePhotoCellLabel(labelWithString: "")
    let focusRingView = NativePhotoStateOverlayView()
    var imageTask: Task<Void, Never>?
    var hoverWarmupTask: Task<Void, Never>?
    private(set) var photo: Photo?
    private(set) var configuration: Configuration?
    var lastLayout: LayoutInputs?
    var ratingPresentation: RatingPresentation?
    private(set) var mediaKind: LibraryMediaKind?
    private var renderedState: NativePhotoCellRenderedState?
    var isShowingPlaceholder = true {
        didSet {
            if !isShowingPlaceholder, thumbnailView.image != nil {
                PerformanceMetricsRecorder.shared.startupMilestone("StartupToThumbnailAssignment")
            }
        }
    }
    var isKeyboardFocused = false
    var isHovered = false
    var isPlayableCell = false
    var mediaProgress: CALayer?
    var videoPreview: VideoGridPreview?
    var mediaPreviewTime: Double?

    var representedPhotoID: UUID? { renderedState?.photoID }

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
    @objc var accessibilityLabel: String? { renderedState?.filename }
    @objc var accessibilityValue: Any? {
        guard let value = accessibilityMetadata?.value else { return nil }
        guard isPlayableCell, !badgeView.isHidden, configuration?.isUnavailable == false else { return value }
        return value + " · " + badgeView.text
    }
    @objc var accessibilityHelp: String? { accessibilityMetadata?.help }
    @objc var isAccessibilitySelected: Bool { isSelected }

    var accessibilityMetadata: NativePhotoCellAccessibilityMetadata? {
        guard let photo = renderedState, let configuration else { return nil }
        return NativePhotoCellAccessibilityMetadata(
            filename: photo.filename,
            width: photo.width,
            height: photo.height,
            rating: photo.rating,
            colorLabel: photo.colorLabel,
            isSelected: isSelected,
            isKeyboardFocused: isKeyboardFocused,
            isUnavailable: configuration.isUnavailable,
            mediaKind: mediaKind
        )
    }

    override func loadView() {
        view = NativePhotoCollectionItemView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let rootView = view as? NativePhotoCollectionItemView else { return }

        rootView.setAccessibilityRole(.group)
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
        ratingCompactButton.isBordered = false
        ratingCompactButton.imagePosition = .noImage
        ratingCompactButton.alignment = .center
        ratingCompactButton.target = self
        ratingCompactButton.action = #selector(showRatingMenu(_:))
        ratingCompactButton.isHidden = true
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

        badgeView.isHidden = true
        badgeView.setAccessibilityElement(false)

        thumbnailCanvasView.wantsLayer = true
        hoverCaptionContainer.wantsLayer = true
        hoverCaptionContainer.layer?.masksToBounds = true
        hoverCaptionContainer.setAccessibilityElement(false)
        hoverCaptionContainer.isHidden = true
        hoverScrimView.wantsLayer = true
        hoverScrimView.setAccessibilityElement(false)
        hoverCaptionLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        hoverCaptionLabel.textColor = .white
        hoverCaptionLabel.lineBreakMode = .byTruncatingMiddle
        hoverCaptionLabel.maximumNumberOfLines = 1
        hoverCaptionLabel.cell?.truncatesLastVisibleLine = true
        hoverCaptionLabel.setAccessibilityElement(false)
        hoverCaptionLabel.isHidden = true
        hoverCaptionContainer.addSubview(hoverScrimView)
        hoverCaptionContainer.addSubview(hoverCaptionLabel)

        rootView.addSubview(thumbnailCanvasView)
        thumbnailCanvasView.addSubview(thumbnailView)
        thumbnailCanvasView.addSubview(hoverCaptionContainer)
        thumbnailCanvasView.addSubview(focusRingView)
        thumbnailCanvasView.addSubview(badgeView)
        rootView.addSubview(filenameLabel)
        ratingButtons.forEach { rootView.addSubview($0) }
        rootView.addSubview(ratingCompactButton)
        rootView.addSubview(colorLabelButton)
        rootView.onHoverChanged = { [weak self] isHovered in
            self?.hoverAnimator.setHovered(isHovered)
        }
        rootView.onMediaPointer = { [weak self] point in
            guard let self, let point else { self?.mediaPreview.stopMediaPreview(); return }
            guard isPlayableCell else { return }
            mediaPreview.trackMedia(at: thumbnailView.convert(point, from: nil))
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
        let work = PerformanceMetricsRecorder.shared.beginGridWork()
        defer { PerformanceMetricsRecorder.shared.endInterval(work, name: "GridCellReuse") }
        mediaPreview.stopMediaPreview()
        super.prepareForReuse()
        imageTask?.cancel()
        hoverWarmupTask?.cancel()
        hoverWarmupTask = nil
        imageTask = nil
        photo = nil
        configuration = nil
        renderedState = nil
        mediaKind = nil
        lastLayout = nil
        representedObject = nil
        thumbnailView.image = nil
        thumbnailView.layer?.borderWidth = 0
        thumbnailView.alphaValue = 1
        thumbnailCanvasView.alphaValue = 1
        focusRingView.isHidden = true
        isKeyboardFocused = false
        isHovered = false
        isShowingPlaceholder = true
        thumbnailCanvasView.layer?.removeAnimation(forKey: "hoverLift")
        thumbnailCanvasView.layer?.transform = CATransform3DIdentity
        hoverCaptionContainer.layer?.removeAnimation(forKey: "hoverCaptionOpacity")
        hoverCaptionContainer.layer?.removeAnimation(forKey: "hoverCaptionTransform")
        hoverCaptionContainer.alphaValue = 0
        hoverCaptionContainer.layer?.transform = CATransform3DIdentity
        hoverCaptionContainer.isHidden = true
        hoverCaptionLabel.stringValue = ""
        badgeView.isHidden = true
        colorLabelButton.image = nil
        ratingCompactButton.isHidden = true
        if let rootView = view as? NativePhotoCollectionItemView {
            rootView.setAccessibilityIdentifier(nil)
            rootView.setAccessibilityLabel(nil)
            rootView.setAccessibilityValue(nil)
            rootView.setAccessibilityHelp(nil)
            rootView.setAccessibilitySelected(false)
        }
    }

    func apply(photo: Photo, configuration: Configuration) {
        let work = PerformanceMetricsRecorder.shared.beginGridWork()
        defer { PerformanceMetricsRecorder.shared.endInterval(work, name: "GridCellApply") }
        if representedPhotoID != photo.id { thumbnailCanvasView.alphaValue = 1 }
        let newRenderedState = NativePhotoCellRenderedState(
            photo: photo,
            configuration: configuration
        )
        let imageRequestChanged = renderedState?.thumbnailRequestIdentity != newRenderedState.thumbnailRequestIdentity
        let visibleContentChanged = renderedState != newRenderedState
        if imageRequestChanged || configuration.isUnavailable { mediaPreview.stopMediaPreview() }
        self.photo = photo
        self.configuration = configuration

        // SwiftData updates that only affect another presentation (for
        // example a tag or sidebar count) can rebuild the grid's value map.
        // Keep the current callbacks, but do not rewrite labels, badges, AX
        // values or frames when this on-screen cell has not actually changed.
        guard visibleContentChanged else { return }
        let previous = renderedState
        renderedState = newRenderedState
        let id = newRenderedState.photoID.uuidString
        let filename = newRenderedState.filename
        let changedItem = previous?.photoID != newRenderedState.photoID
        if changedItem {
            representedObject = newRenderedState.photoID
            view.setAccessibilityIdentifier("photoCell-\(id)")
            filenameLabel.setAccessibilityIdentifier("photoFilename-\(id)")
            colorLabelButton.setAccessibilityIdentifier("photoColorLabel-\(id)")
        }
        if changedItem || previous?.filename != filename {
            view.setAccessibilityLabel(filename)
            filenameLabel.toolTip = filename
            hoverCaptionLabel.stringValue = filename
        }
        if previous?.filename != filename || previous?.showFilename != configuration.showFilename {
            filenameLabel.stringValue = configuration.showFilename ? filename : ""
            filenameLabel.isHidden = !configuration.showFilename
        }
        if changedItem || previous?.filename != filename || previous?.rating != newRenderedState.rating
            || previous?.batchScope != newRenderedState.batchScope {
            metadataPresenter.updateRatingButtons(newRenderedState, id: id)
        }
        if previous == nil || previous?.colorLabel != newRenderedState.colorLabel
            || previous?.prefersIncreasedContrast != newRenderedState.prefersIncreasedContrast {
            metadataPresenter.updateColorLabelImage(newRenderedState.colorLabel)
        }
        if imageRequestChanged {
            mediaKind = LibraryMediaKind.candidate(for: newRenderedState.thumbnailRequestIdentity.fileURL)
            isPlayableCell = mediaKind == .video || mediaKind == .audio
            loadThumbnail(photo: photo, configuration: configuration)
        }
        // Resolve the synchronous preview first so badges and geometry see the final image.
        metadataPresenter.updateBadge()
        updateSelectionAppearance()
        if isHovered { hoverAnimator.updatePresentation(animated: false) }
        if !isPlayableCell { updateAccessibilityMetadata() }
    }

    override var isSelected: Bool {
        didSet {
            guard oldValue != isSelected else { return }
            updateSelectionAppearance()
            // A focused item changes between outer and inset rings without a resize.
            if isKeyboardFocused { layoutPhotoContent() }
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
}
