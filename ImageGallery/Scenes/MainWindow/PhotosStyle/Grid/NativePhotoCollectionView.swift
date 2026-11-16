import AppKit

@MainActor
private final class NativePhotoMarqueeOverlayView: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !bounds.isEmpty else { return }
        NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
        bounds.fill()
        NSColor.controlAccentColor.withAlphaComponent(0.85).setStroke()
        let outline = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        outline.lineWidth = 1
        outline.stroke()
    }
}

/// The narrow AppKit interaction boundary for selection, marquee selection,
/// contextual menus, and keyboard focus inside the native photo grid.
@MainActor
final class NativePhotoCollectionView: NSCollectionView {
    var onDoubleClick: ((IndexPath) -> Void)?
    var onKeyboardFocusChanged: ((IndexPath?) -> Void)?
    var onSelectionCommitted: ((IndexPath?) -> Void)?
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
    private var marqueeSelectionAtStart: Set<IndexPath> = []
    private var marqueeExtendsSelection = false
    private var marqueeRect: NSRect?
    private lazy var marqueeOverlayView: NativePhotoMarqueeOverlayView = {
        let overlay = NativePhotoMarqueeOverlayView(frame: .zero)
        overlay.isHidden = true
        overlay.wantsLayer = true
        overlay.layer?.zPosition = 1_000
        return overlay
    }()

    override var acceptsFirstResponder: Bool { true }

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

    override func mouseDown(with event: NSEvent) {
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
        guard marqueeStartPoint != nil else {
            super.mouseUp(with: event)
            return
        }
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
        // Return and Space open the current photo in every browsing
        // presentation. Keep modifier variants available to the responder
        // chain for commands.
        if NativePhotoGridKeyboardActivationPolicy.shouldOpen(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags
        ),
           let indexPath = selectionIndexPaths.first {
            onDoubleClick?(indexPath)
            return
        }
        let navigationKeyCodes: Set<UInt16> = [115, 116, 119, 121, 123, 124, 125, 126]
        let isNavigation = navigationKeyCodes.contains(event.keyCode)
        super.keyDown(with: event)
        guard isNavigation else { return }
        // AppKit may publish its native selection delegate callbacks after
        // `keyDown` returns. Resolve the final selected item on the next main
        // actor turn so the focus marker is not overwritten by that update.
        Task { @MainActor [weak self] in
            guard let self else { return }
            let focusedIndexPath = NativePhotoGridKeyboardFocusPolicy.focusedIndexPath(
                after: event.keyCode,
                selectedIndexPaths: selectionIndexPaths
            )
            onKeyboardFocusChanged?(focusedIndexPath)
            onSelectionCommitted?(focusedIndexPath)
        }
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            onKeyboardFocusChanged?(nil)
        }
        return resigned
    }
}

/// Keeps native key-code handling small and testable while leaving the
/// collection view responsible only for responder-chain dispatch.
nonisolated enum NativePhotoGridKeyboardActivationPolicy {
    static func shouldOpen(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        let isPlainActivation = modifiers
            .intersection(.deviceIndependentFlagsMask)
            .isEmpty
        return isPlainActivation && (keyCode == 36 || keyCode == 49)
    }
}

nonisolated enum NativePhotoGridMarqueeSelectionPolicy {
    static func selection<Element: Hashable>(
        initial: Set<Element>,
        hits: Set<Element>,
        extendsSelection: Bool
    ) -> Set<Element> {
        extendsSelection ? initial.union(hits) : hits
    }
}

/// Decides when a press that began on a thumbnail becomes a marquee drag.
/// Keeping this pure and nonisolated makes the click-vs-drag boundary testable
/// without driving AppKit events.
nonisolated enum NativePhotoGridDragStartPolicy {
    /// Pointer travel (in points) that turns a click into a box-select,
    /// matching AppKit's conventional drag slop so ordinary clicks and
    /// double-clicks are never mistaken for a marquee.
    static let dragThreshold: CGFloat = 4

    static func shouldStartMarquee(from start: NSPoint, to current: NSPoint) -> Bool {
        let dx = current.x - start.x
        let dy = current.y - start.y
        return dx * dx + dy * dy >= dragThreshold * dragThreshold
    }
}

nonisolated enum NativePhotoGridKeyboardFocusPolicy {
    static func focusedIndexPath(
        after keyCode: UInt16,
        selectedIndexPaths: Set<IndexPath>
    ) -> IndexPath? {
        guard !selectedIndexPaths.isEmpty else { return nil }
        switch keyCode {
        case 123, 126, 115, 116:
            return selectedIndexPaths.min { $0.item < $1.item }
        case 124, 125, 119, 121:
            return selectedIndexPaths.max { $0.item < $1.item }
        default:
            return selectedIndexPaths.first
        }
    }
}
