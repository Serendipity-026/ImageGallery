import AppKit

@MainActor
private final class NativePhotoMarqueeOverlayView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !bounds.isEmpty else { return }
        // White reads as a highlight over dark photo thumbnails; a light
        // appearance falls back to the label colour. Accent blue stays reserved
        // for committed selection.
        let isDark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let marqueeColor = NativePhotoGridMarqueeStyle.color(isDarkAppearance: isDark)
        marqueeColor.withAlphaComponent(NativePhotoGridMarqueeStyle.fillAlpha).setFill()
        bounds.fill()
        marqueeColor.withAlphaComponent(NativePhotoGridMarqueeStyle.strokeAlpha).setStroke()
        let outline = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        outline.lineWidth = NativePhotoGridMarqueeStyle.strokeWidth
        outline.stroke()
    }
}

/// The narrow AppKit interaction boundary for selection, marquee selection,
/// contextual menus, and keyboard focus inside the native photo grid.
@MainActor
final class NativePhotoCollectionView: NSCollectionView {
    // Recycling can remove the previous tracking area before it reports
    // mouseExited. A late exit from that cell must not clear the new hover.
    private weak var hoveredCell: NativePhotoCollectionItemView?

    func updateHover(for cell: NativePhotoCollectionItemView, inside: Bool) {
        if inside {
            if hoveredCell !== cell { hoveredCell?.onHoverChanged?(false) }
            hoveredCell = cell
        } else if hoveredCell === cell {
            hoveredCell = nil
        }
        cell.onHoverChanged?(inside)
    }

    var onDoubleClick: ((IndexPath) -> Void)?
    var onOpenSelection: (() -> Bool)?
    var onKeyboardFocusChanged: ((IndexPath?) -> Void)?
    var onSelectionCommitted: ((IndexPath?) -> Void)?
    /// Directional keyboard navigation is resolved by the coordinator, which
    /// owns the ordered IDs, column count and focus anchor. The return value
    /// reports whether the key was consumed so PageUp/PageDown can keep
    /// flowing to AppKit's native responder handling.
    var onNavigateKey: ((UInt16) -> Bool)?
    /// Delete/Forward Delete are handled here rather than left to the SwiftUI
    /// `.onDeleteCommand` on the ancestor surface: the collection becomes first
    /// responder on click, so AppKit resolves `deleteBackward:` inside this
    /// view and the command never travels far enough to reach SwiftUI.
    var onDeleteKey: (() -> Bool)?
    /// Lets the coordinator hold off SwiftUI selection snapshots until the
    /// pointer is released and the final rectangle has been published.
    var onMarqueeStateChanged: ((Bool) -> Void)?
    private var pendingPointerSelectionIndexPath: IndexPath?
    private var pointerSelectionAnchorIndexPath: IndexPath?
    /// Where the current press began, regardless of whether it landed on an
    /// item or empty space. A press on an item starts as a click (so single
    /// click selection, double click open and Shift/Cmd selection still work)
    /// and upgrades to a marquee only after the pointer travels past the slop
    /// threshold. This lets a drag from *anywhere* box-select, including from
    /// a thumbnail, without ever starting a system drag of the photo.
    private var pendingDragStartPoint: NSPoint?
    private var marqueeStartPoint: NSPoint?
    /// True while the pointer owns the selection through a marquee rectangle.
    /// The coordinator must not apply its SwiftUI selection snapshot now, or
    /// the live rectangle would be erased on the next update pass.
    var isTrackingMarquee: Bool { marqueeStartPoint != nil }
    private var marqueeSelectionAtStart: Set<IndexPath> = []
    private var marqueeExtendsSelection = false
    private var marqueeRect: NSRect?
    private var marqueeDragEvents = 0
    private lazy var marqueeOverlayView: NativePhotoMarqueeOverlayView = {
        let overlay = NativePhotoMarqueeOverlayView(frame: .zero)
        overlay.isHidden = true
        overlay.wantsLayer = true
        overlay.layer?.zPosition = 1_000
        return overlay
    }()

    override var acceptsFirstResponder: Bool { true }

    func visiblePhotoItem(for photoID: UUID) -> NativePhotoCollectionItem? {
        visibleItems().lazy.compactMap { $0 as? NativePhotoCollectionItem }
            .first { $0.representedPhotoID == photoID }
    }

    /// 共享元素转场的起点：屏幕上正在显示的那张缩略图。
    ///
    /// 只查可见 item：照片不在可见范围内（例如从胶片带或菜单打开），
    /// 没有真实的起点矩形可用，宁可返回 nil 让调用方退化成淡入。
    func sharedTransitionSource(for photoID: UUID) -> PhotoViewerTransitionSource? {
        guard let item = visiblePhotoItem(for: photoID),
            let image = item.displayedThumbnailImage,
            let screenRect = item.thumbnailScreenRect()
        else { return nil }

        return PhotoViewerTransitionSource(
            photoID: photoID,
            image: image,
            screenRect: screenRect,
            cornerRadius: item.thumbnailCornerRadius
        )
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        guard let indexPath = indexPathForItem(at: point),
              let item = item(at: indexPath) as? NativePhotoCollectionItem else {
            return super.menu(for: event)
        }
        // NSCollectionView owns the native context-menu lookup. Resolve the
        // clicked item here instead of relying on its child-view responder
        // chain, which is not consulted consistently for collection cells.
        return item.makeContextMenu()
    }

    override func rightMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let indexPath = indexPathForItem(at: point),
              let item = item(at: indexPath) as? NativePhotoCollectionItem else {
            super.rightMouseDown(with: event)
            return
        }

        // A right click on an unselected cell follows Finder's selection
        // model; a click inside an existing multi-selection preserves it.
        if !selectionIndexPaths.contains(indexPath) {
            selectionIndexPaths = [indexPath]
            onSelectionCommitted?(indexPath)
        }
        window?.makeFirstResponder(self)
        guard let menu = item.makeContextMenu() else {
            super.rightMouseDown(with: event)
            return
        }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    /// Finder and Photos select the clicked photo even when the window is not
    /// key yet. Without this, the first click on an inactive window is spent
    /// on activation and the selection command is silently dropped.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        hoveredCell?.onMediaPointer?(nil)
        // AppKit and UI automation can represent a contextual click either as
        // a right-mouse event or as Control + primary click. Route both
        // variants through the same explicit collection-level menu path.
        if event.modifierFlags.contains(.control) {
            rightMouseDown(with: event)
            return
        }
        onKeyboardFocusChanged?(nil)
        let point = convert(event.locationInWindow, from: nil)
        pendingDragStartPoint = point
        pendingPointerSelectionIndexPath = indexPathForItem(at: point)
        guard let clickedIndexPath = pendingPointerSelectionIndexPath else {
            pointerSelectionAnchorIndexPath = nil
            beginMarquee(at: point, event: event)
            window?.makeFirstResponder(self)
            return
        }
        if event.modifierFlags.contains(.shift),
           let anchor = pointerSelectionAnchorIndexPath,
           anchor.section == clickedIndexPath.section {
            let lower = min(anchor.item, clickedIndexPath.item)
            let upper = max(anchor.item, clickedIndexPath.item)
            selectionIndexPaths = Set(
                (lower...upper).map { IndexPath(item: $0, section: clickedIndexPath.section) }
            )
            window?.makeFirstResponder(self)
            onSelectionCommitted?(clickedIndexPath)
            return
        }
        super.mouseDown(with: event)
        // `super` may temporarily route focus through the clicked item. Make
        // the collection the final responder so subsequent native arrow-key
        // navigation has an explicit keyboard target.
        window?.makeFirstResponder(self)
        pointerSelectionAnchorIndexPath = clickedIndexPath
        onSelectionCommitted?(clickedIndexPath)
        guard event.clickCount == 2 else { return }
        onDoubleClick?(clickedIndexPath)
    }

    override func mouseDragged(with event: NSEvent) {
        let currentPoint = convert(event.locationInWindow, from: nil)
        if marqueeStartPoint == nil,
           let start = pendingDragStartPoint,
           NativePhotoGridDragStartPolicy.shouldStartMarquee(
               from: start, to: currentPoint
           ) {
            // The press began on a thumbnail and has now travelled far enough
            // to be a drag. Convert it into a marquee so it box-selects rather
            // than being left to AppKit (which no longer has a drag source).
            beginMarquee(at: start, event: event)
        }
        guard let marqueeStartPoint else {
            super.mouseDragged(with: event)
            return
        }
        autoscroll(with: event)
        updateMarquee(from: marqueeStartPoint, to: currentPoint)
    }

    override func mouseUp(with event: NSEvent) {
        defer { pendingDragStartPoint = nil }
        guard let marqueeStartPoint else {
            super.mouseUp(with: event)
            return
        }
        // Resolve the rectangle from the release position as well. A very fast
        // drag — and any synthesized one — can deliver the release without a
        // usable sequence of intermediate drags, and the final rectangle is
        // the one the user is actually asking for.
        updateMarquee(
            from: marqueeStartPoint,
            to: convert(event.locationInWindow, from: nil)
        )
        let preferredIndexPath = selectionIndexPaths.max { $0.item < $1.item }
        pointerSelectionAnchorIndexPath = preferredIndexPath
        onSelectionCommitted?(preferredIndexPath)
        endMarquee()
    }

    private func beginMarquee(at point: NSPoint, event: NSEvent) {
        if marqueeOverlayView.superview == nil {
            addSubview(marqueeOverlayView, positioned: .above, relativeTo: nil)
        }
        marqueeStartPoint = point
        marqueeDragEvents = 0
        onMarqueeStateChanged?(true)
        marqueeSelectionAtStart = selectionIndexPaths
        marqueeExtendsSelection = event.modifierFlags.contains(.command)
        marqueeRect = NSRect(origin: point, size: .zero)
        marqueeOverlayView.isHidden = true
        if !marqueeExtendsSelection {
            selectionIndexPaths = []
            onSelectionCommitted?(nil)
        }
    }

    private func updateMarquee(from start: NSPoint, to current: NSPoint) {
        let previousRect = marqueeRect
        let rect = NSRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
        marqueeRect = rect
        marqueeDragEvents += 1
        if previousRect != rect {
            marqueeOverlayView.frame = rect
            marqueeOverlayView.isHidden = rect.width < 1 || rect.height < 1
            marqueeOverlayView.needsDisplay = true
        }

        let hitIndexPaths = Set(
            collectionViewLayout?.layoutAttributesForElements(in: rect)
                .filter {
                    $0.representedElementCategory == .item &&
                        $0.frame.intersects(rect)
                }
                .compactMap(\.indexPath) ?? []
        )
        selectionIndexPaths = NativePhotoGridMarqueeSelectionPolicy.selection(
            initial: marqueeSelectionAtStart,
            hits: hitIndexPaths,
            extendsSelection: marqueeExtendsSelection
        )
        onSelectionCommitted?(selectionIndexPaths.max { $0.item < $1.item })
    }

    private func endMarquee() {
        onMarqueeStateChanged?(false)
        marqueeOverlayView.isHidden = true
        marqueeOverlayView.frame = .zero
        marqueeStartPoint = nil
        marqueeSelectionAtStart = []
        marqueeExtendsSelection = false
        marqueeRect = nil
    }

    func consumePendingPointerSelection(in indexPaths: Set<IndexPath>) -> Bool {
        guard let pendingPointerSelectionIndexPath,
              indexPaths.contains(pendingPointerSelectionIndexPath) else {
            return false
        }
        self.pendingPointerSelectionIndexPath = nil
        return true
    }

    override func keyDown(with event: NSEvent) {
        // Delete is a selection command, not a browsing key. Resolve it here so
        // ⌫ behaves identically whether the responder chain stops at the grid
        // or continues to the SwiftUI surface behind it.
        if NativePhotoGridDeleteKeyPolicy.shouldDelete(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags
        ),
           onDeleteKey?() == true {
            return
        }
        // Space has no browsing action any more. Consume it so the press does
        // not travel up the responder chain and end in AppKit's alert beep.
        if NativePhotoGridKeyboardActivationPolicy.shouldSwallow(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags
        ) {
            return
        }
        // Return opens the full viewer. Modifier variants stay on the
        // responder chain for menu commands.
        if NativePhotoGridKeyboardActivationPolicy.shouldOpen(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags
        ),
           onOpenSelection?() == true {
            return
        }
        // Arrow keys and Home/End use directional navigation so Up/Down move
        // by a full row, matching Finder's icon view. The coordinator owns the
        // ordered IDs and column count needed to resolve the target item.
        if NativePhotoGridKeyboardNavigationPolicy.shouldNavigate(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags
        ),
           onNavigateKey?(event.keyCode) == true {
            return
        }
        // PageUp/PageDown and all other keys keep AppKit's native handling;
        // their selection callbacks still refresh the focus ring through the
        // collection view delegate.
        super.keyDown(with: event)
    }

    /// ⌫ and the menu's Delete command converge on `deleteBackward:` through
    /// `interpretKeyEvents`, which resolves the receiver along the responder
    /// chain. That makes this a steadier entry than `keyDown`, which only fires
    /// when this view happens to hold first responder.
    override func deleteBackward(_ sender: Any?) {
        if onDeleteKey?() == true { return }
        super.deleteBackward(sender)
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            onKeyboardFocusChanged?(nil)
        }
        return resigned
    }
}
