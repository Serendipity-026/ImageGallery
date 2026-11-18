//
//  NativePhotoGridInteractionPolicies.swift
//  ImageGallery
//
//  Pure, nonisolated decision helpers for the AppKit photo grid. Keeping them
//  out of the collection view itself lets the view stay a thin responder-chain
//  boundary while every interaction rule is unit-testable without AppKit events.
//

import AppKit

/// Keeps native key-code handling small and testable while leaving the
/// collection view responsible only for responder-chain dispatch.
///
/// Return is the only activation key: it opens the photo in the full viewer.
/// Space used to raise the system Quick Look panel; that mapping is gone, so
/// the grid now swallows it instead of leaving an unhandled key press that
/// would ring the system alert.
nonisolated enum NativePhotoGridKeyboardActivationPolicy {
    /// 36 is Return. A plain Return opens the photo in the full viewer.
    static func shouldOpen(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        isPlainActivation(modifiers) && keyCode == 36
    }

    /// 49 is Space. It no longer maps to an action; the grid consumes it so
    /// AppKit does not beep for a key nobody handles.
    static func shouldSwallow(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        isPlainActivation(modifiers) && keyCode == 49
    }

    private static func isPlainActivation(_ modifiers: NSEvent.ModifierFlags) -> Bool {
        modifiers.intersection(.deviceIndependentFlagsMask).isEmpty
    }
}

/// Decides when a key press means "delete the current photo selection".
/// The collection view is first responder after a click, so ⌫ never reaches
/// the SwiftUI `.onDeleteCommand` handler on the ancestor surface: AppKit
/// sends `deleteBackward:` to the collection view and, without a handler
/// here, the command dies at the end of the responder chain.
nonisolated enum NativePhotoGridDeleteKeyPolicy {
    /// 51 is Delete (⌫), 117 is Forward Delete (⌦).
    static let deleteKeyCodes: Set<UInt16> = [51, 117]

    static func shouldDelete(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard deleteKeyCodes.contains(keyCode) else { return false }
        // Only chords that belong to a menu or a system command opt out.
        // Shift-Delete is still a delete in Finder, and synthesized events
        // routinely arrive carrying `.function`, `.numericPad`, or `.capsLock`,
        // so requiring an empty modifier set would drop real key presses.
        let reserved: NSEvent.ModifierFlags = [.command, .control, .option]
        return modifiers.intersection(reserved).isEmpty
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

/// Pure directional navigation for the icon grid. Left/Right step by one
/// item; Up/Down step by a full row; Home/End jump to the list edges. Every
/// move is clamped to `[0, itemCount)`, so navigation never wraps or escapes
/// the collection — the same boundary behaviour as Finder's icon view.
nonisolated enum NativePhotoGridKeyboardNavigationPolicy {
    static let keyLeft: UInt16 = 123
    static let keyRight: UInt16 = 124
    static let keyUp: UInt16 = 126
    static let keyDown: UInt16 = 125
    static let keyHome: UInt16 = 115
    /// kVK_End. `116` is PageUp, which must keep AppKit's native paging.
    static let keyEnd: UInt16 = 119

    static func isDirectional(_ keyCode: UInt16) -> Bool {
        keyCode == keyLeft || keyCode == keyRight || keyCode == keyUp ||
        keyCode == keyDown || keyCode == keyHome || keyCode == keyEnd
    }

    /// Bare directional keys belong to custom grid navigation; modified ones do
    /// not. Shift+Arrow is AppKit's native range extension and Command/Option/
    /// Control carry their own semantics, so those must stay on the responder
    /// chain. `.function` and `.numericPad` are deliberately ignored because
    /// they are exactly what Fn+Left/Fn+Right (Home/End) produce.
    static func shouldNavigate(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard isDirectional(keyCode) else { return false }
        let reserved: NSEvent.ModifierFlags = [.shift, .control, .option, .command]
        return modifiers.intersection(reserved).isEmpty
    }

    /// Resolves the destination item from the current focus anchor. With no
    /// anchor yet (nothing focused or selected), the first arrow press enters
    /// the grid at its first item — or the last item for End — so keyboard
    /// navigation starts instead of doing nothing. This matches the list's
    /// entry behaviour and Finder's icon view.
    static func targetIndex(
        from current: Int?,
        keyCode: UInt16,
        columnCount: Int,
        itemCount: Int
    ) -> Int? {
        guard itemCount > 0, isDirectional(keyCode) else { return nil }
        guard let current, current >= 0, current < itemCount else {
            return keyCode == keyEnd ? itemCount - 1 : 0
        }
        let rowStep = max(1, columnCount)
        let target: Int
        switch keyCode {
        case keyLeft:  target = current - 1
        case keyRight: target = current + 1
        case keyUp:    target = current - rowStep
        case keyDown:  target = current + rowStep
        case keyHome:  target = 0
        case keyEnd:   target = itemCount - 1
        default:       return nil
        }
        return min(max(target, 0), itemCount - 1)
    }
}

/// One neutral highlight colour for everything the grid paints over a photo:
/// the live rubber band and the committed selection ring. They must resolve to
/// the same colour — an accent-blue selection ring next to a white marquee made
/// a finished box-selection look like a different state than a clicked photo.
/// White reads as a highlight over photo thumbnails; a light appearance falls
/// back to black, where white would vanish against the canvas.
nonisolated enum NativePhotoGridHighlightStyle {
    static func color(isDarkAppearance: Bool) -> NSColor {
        isDarkAppearance ? .white : .black
    }

    /// Keyboard focus on an already selected cell has to stay visible against
    /// the highlight itself, so it uses the opposite polarity instead of the
    /// system's white-on-accent text colour.
    static func focusContrastColor(isDarkAppearance: Bool) -> NSColor {
        color(isDarkAppearance: !isDarkAppearance)
    }
}

/// The rubber-band rectangle is a neutral highlight, not a selection state.
/// The marquee and the selection ring share one colour rule so a drag in
/// progress and the photos it has already claimed read as the same gesture.
nonisolated enum NativePhotoGridMarqueeStyle {
    static let fillAlpha: CGFloat = 0.12
    static let strokeAlpha: CGFloat = 0.85
    static let strokeWidth: CGFloat = 1

    static func color(isDarkAppearance: Bool) -> NSColor {
        NativePhotoGridHighlightStyle.color(isDarkAppearance: isDarkAppearance)
    }
}
