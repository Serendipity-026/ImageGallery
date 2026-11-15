import Foundation

/// Facts supplied by the AppKit boundary. Keeping the decision independent of
/// NSApp makes modal, sheet, and unrelated-window combinations reproducible.
nonisolated enum ViewerKeyboardRoutingPolicy {
    static func accepts(
        isOwnerWindow: Bool,
        isAssociatedInspector: Bool,
        hasModalWindow: Bool,
        hasAttachedSheet: Bool
    ) -> Bool {
        !hasModalWindow && !hasAttachedSheet && (isOwnerWindow || isAssociatedInspector)
    }
}
