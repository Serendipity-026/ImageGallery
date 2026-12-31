import AppKit
import QuartzCore

/// Value snapshot for the parts of a photo collection item that are actually
/// rendered. `Photo` is a mutable SwiftData reference, so comparing the model
/// instance itself cannot tell an AppKit cell whether its pixels changed.
@MainActor
struct NativePhotoCellRenderedState: Equatable {
    struct ThumbnailRequestIdentity: Equatable {
        let photoID: UUID
        let fileURL: URL
        let thumbnailCacheQuality: ThumbnailCacheQuality
        let thumbnailRefreshToken: UInt
    }

    let photoID: UUID
    let filename: String
    let width: Int
    let height: Int
    let rating: Int
    let batchScope: BatchRatingScope?
    let colorLabel: String?
    let cornerRadius: CGFloat
    let showFilename: Bool
    let showKindBadges: Bool
    let showImageKindBadges: Bool
    let isUnavailable: Bool
    /// Display preferences are part of the rendered contract. The grid may
    /// keep the same photos and thumbnail requests while macOS changes
    /// Increase Contrast, so omitting this would skip repainting visible cells.
    let prefersIncreasedContrast: Bool
    let thumbnailRequestIdentity: ThumbnailRequestIdentity

    init(photo: Photo, configuration: NativePhotoCollectionItem.Configuration) {
        photoID = photo.id
        filename = photo.filename
        width = photo.width
        height = photo.height
        rating = photo.rating
        batchScope = configuration.contextMenuActions.scope(for: photo)
        colorLabel = photo.colorLabel
        cornerRadius = configuration.cornerRadius
        showFilename = configuration.showFilename
        showKindBadges = configuration.showKindBadges
        showImageKindBadges = configuration.showImageKindBadges
        isUnavailable = configuration.isUnavailable
        prefersIncreasedContrast = increaseContrastOverride
        thumbnailRequestIdentity = ThumbnailRequestIdentity(
            photoID: photo.id,
            fileURL: photo.fileURL,
            thumbnailCacheQuality: configuration.thumbnailCacheQuality,
            thumbnailRefreshToken: configuration.thumbnailRefreshToken
        )
    }
}

@MainActor
struct NativePhotoCellAccessibilityMetadata: Equatable {
    let label: String
    let value: String
    let help: String
    let isSelected: Bool

    init(
        filename: String,
        width: Int,
        height: Int,
        rating: Int,
        colorLabel: String?,
        isSelected: Bool,
        isKeyboardFocused: Bool,
        isUnavailable: Bool,
        mediaKind: LibraryMediaKind? = nil
    ) {
        label = filename
        self.isSelected = isSelected
        var valueParts = [
            isSelected ? Copy.Accessibility.accessibilitySelected : Copy.Accessibility.accessibilityUnselected,
            rating > 0 ? Copy.Navigation.ratingStars(rating) : Copy.Feedback.detailNoRating,
            colorLabel == nil
                ? PhotoColorLabelPresentation.name(for: nil)
                : "\(String(localized: "colorLabel", defaultValue: "色标")): \(PhotoColorLabelPresentation.name(for: colorLabel))",
        ]
        if isKeyboardFocused { valueParts.append(Copy.Accessibility.a11yPhotoKeyboardFocused) }
        if isUnavailable { valueParts.append(Copy.Accessibility.a11yPhotoUnavailable) }
        value = valueParts.joined(separator: "，")

        var details: [String]
        switch mediaKind {
        case .video: details = [String(localized: "mediaKindVideo", defaultValue: "视频")]
        case .audio: details = [String(localized: "mediaKindAudio", defaultValue: "音频")]
        case .document: details = [LibraryMediaKind.document.sidebarTitle]
        case .webLink: details = [LibraryMediaKind.webLink.sidebarTitle]
        default: details = ["\(width) × \(height)"]
        }
        if isUnavailable {
            details.append(Copy.Accessibility.a11yPhotoUnavailable)
        }
        if mediaKind == .webLink {
            details.append(String(localized: "mediaOpenExternalHint", defaultValue: "按下在默认应用中打开"))
        } else if mediaKind == .document || mediaKind == .video || mediaKind == .audio {
            details.append(String(localized: "mediaOpenPreviewHint", defaultValue: "按下打开预览"))
        } else {
            details.append(Copy.Accessibility.a11yThumbnailCellHint)
        }
        help = details.joined(separator: "，")
    }
}

@MainActor
class NativePhotoContextMenuHostingView: NSView {
    var menuProvider: (() -> NSMenu?)?

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }

    /// Finder and Photos act on the first click even while the window is still
    /// inactive. Without this, AppKit spends that click on activation and never
    /// delivers `mouseDown`, so the selection command is silently dropped and
    /// the following ⌫ has nothing to delete.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    // AppKit delivers the whole press–drag–release sequence to the view that
    // was hit, and a cell is built from plain display views. Forwarding all
    // three keeps the collection view the single owner of selection, click and
    // marquee state instead of leaving a click on a thumbnail inert and a drag
    // from a thumbnail unable to upgrade into a marquee.
    override func mouseDown(with event: NSEvent) {
        guard let collectionView = nearestPhotoCollectionView else {
            super.mouseDown(with: event)
            return
        }
        collectionView.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let collectionView = nearestPhotoCollectionView else {
            super.mouseDragged(with: event)
            return
        }
        collectionView.mouseDragged(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        guard let collectionView = nearestPhotoCollectionView else {
            super.mouseUp(with: event)
            return
        }
        collectionView.mouseUp(with: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        if let collectionView = nearestPhotoCollectionView {
            // Let the collection view own selection changes before presenting
            // the menu. This keeps an unselected right-click consistent with
            // Finder instead of bypassing the collection's native state.
            collectionView.rightMouseDown(with: event)
            return
        }
        guard let menu = menu(for: event) else {
            super.rightMouseDown(with: event)
            return
        }
        // Use the view that actually received the event as the popup anchor.
        // This avoids NSCollectionView's inconsistent implicit forwarding of
        // contextual-menu requests through an item view hierarchy.
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    fileprivate var nearestPhotoCollectionView: NativePhotoCollectionView? {
        var ancestor = superview
        while let current = ancestor {
            if let collectionView = current as? NativePhotoCollectionView {
                return collectionView
            }
            ancestor = current.superview
        }
        return nil
    }
}

@MainActor
final class NativePhotoCollectionItemView: NativePhotoContextMenuHostingView {
    var onHoverChanged: ((Bool) -> Void)?
    var onMediaPointer: ((NSPoint?) -> Void)?
    /// Selection and marquee highlights resolve per appearance, so the cell has
    /// to repaint when the window switches between Aqua and Dark Aqua instead of
    /// keeping the previous polarity.
    var onEffectiveAppearanceChanged: (() -> Void)?
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onEffectiveAppearanceChanged?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        // AppKit follows the visible rect as the clip view scrolls.
        if trackingArea == nil {
            let area = NSTrackingArea(
                rect: .zero,
                options: [.activeInKeyWindow, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            trackingArea = area
        }
        // Discard only stale hover, leaving entry to AppKit's hit testing.
        if let window, !visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) {
            onHoverChanged?(false)
        }
    }

    override func mouseEntered(with event: NSEvent) {
        guard let window, visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return }
        nearestPhotoCollectionView?.updateHover(for: self, inside: true)
        onMediaPointer?(event.locationInWindow)
    }

    override func mouseMoved(with event: NSEvent) {
        onMediaPointer?(event.locationInWindow)
        super.mouseMoved(with: event)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        if let newWindow {
            NotificationCenter.default.addObserver(self, selector: #selector(endHover),
                name: NSWindow.didResignKeyNotification, object: newWindow)
        } else { endHover() }
        super.viewWillMove(toWindow: newWindow)
    }

    @objc private func endHover() {
        onHoverChanged?(false)
    }

    override func viewDidHide() {
        super.viewDidHide()
        endHover()
    }

    override func mouseExited(with event: NSEvent) {
        nearestPhotoCollectionView?.updateHover(for: self, inside: false)
    }

}

@MainActor
final class NativePhotoThumbnailCanvasView: NativePhotoContextMenuHostingView {
    override var isFlipped: Bool { true }

    // NSImageView is otherwise the hit-tested child, which bypasses the
    // collection item's `menu(for:)` implementation. The canvas contains no
    // independently interactive controls, so it is the stable input target
    // for the whole thumbnail subtree.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard super.hitTest(point) != nil else { return nil }
        return self
    }
}

@MainActor
final class NativePhotoStateOverlayView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// The filename under a thumbnail is display-only. Left clicks have to reach
/// the collection view (selection, marquee, click-to-activate) instead of being
/// swallowed by an `NSTextField` that has nothing to do with them.
@MainActor
final class NativePhotoCellLabel: NSTextField {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Hover caption layer for the AppKit grid. It is display-only: the filename
/// already exists on the item's accessibility label, so the caption is hidden
/// from AX and never becomes a second click target.
@MainActor
final class NativePhotoHoverCaptionView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// A bottom-weighted scrim so the white filename stays legible over a bright
/// photograph without putting a solid bar across the whole thumbnail.
@MainActor
final class NativePhotoHoverScrimView: NSView {
    override func makeBackingLayer() -> CALayer {
        let gradient = CAGradientLayer()
        gradient.colors = [
            NSColor.clear.cgColor,
            NSColor.black.withAlphaComponent(0.62).cgColor,
        ]
        gradient.locations = [0.35, 1]
        gradient.startPoint = CGPoint(x: 0.5, y: 1)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        return gradient
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
