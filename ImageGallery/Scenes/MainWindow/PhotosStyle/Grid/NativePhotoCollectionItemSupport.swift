import AppKit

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
    let isFavorite: Bool
    let cornerRadius: CGFloat
    let showFilename: Bool
    let showRatingBadge: Bool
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
        isFavorite = photo.isFavorite
        cornerRadius = configuration.cornerRadius
        showFilename = configuration.showFilename
        showRatingBadge = configuration.showRatingBadge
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

/// A narrow AppKit boundary for exporting one existing photo to Finder.
/// Publishing only `public.file-url` lets the destination perform the copy;
/// this object never receives a destination URL and cannot move the source.
@MainActor
final class NativePhotoFileDragWriter: NSObject, NSPasteboardWriting {
    let fileURL: URL

    private init(fileURL: URL) {
        self.fileURL = fileURL.standardizedFileURL
    }

    static func make(
        fileURL: URL,
        isUnavailable: Bool,
        fileExists: (String) -> Bool = FileManager.default.fileExists(atPath:)
    ) -> NativePhotoFileDragWriter? {
        guard fileURL.isFileURL,
              !isUnavailable,
              fileExists(fileURL.path) else { return nil }
        return NativePhotoFileDragWriter(fileURL: fileURL)
    }

    func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        [.fileURL]
    }

    func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        guard type == .fileURL else { return nil }
        return fileURL.absoluteString
    }
}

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
        isFavorite: Bool,
        isSelected: Bool,
        isKeyboardFocused: Bool,
        isUnavailable: Bool
    ) {
        label = filename
        self.isSelected = isSelected
        var valueParts = [
            isSelected ? Copy.accessibilitySelected : Copy.accessibilityUnselected,
            isFavorite ? Copy.a11yPhotoFavorite : Copy.a11yPhotoNotFavorite,
            rating > 0 ? Copy.ratingStars(rating) : Copy.detailNoRating,
        ]
        if isKeyboardFocused { valueParts.append(Copy.a11yPhotoKeyboardFocused) }
        if isUnavailable { valueParts.append(Copy.a11yPhotoUnavailable) }
        value = valueParts.joined(separator: "，")

        var details = ["\(width) × \(height)"]
        if isUnavailable {
            details.append(Copy.a11yPhotoUnavailable)
        }
        details.append(Copy.a11yThumbnailCellHint)
        help = details.joined(separator: "，")
    }
}

@MainActor
class NativePhotoContextMenuHostingView: NSView {
    var menuProvider: (() -> NSMenu?)?

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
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

    private var nearestPhotoCollectionView: NativePhotoCollectionView? {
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
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.activeInKeyWindow, .inVisibleRect, .mouseEnteredAndExited],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        onHoverChanged?(false)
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
