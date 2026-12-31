import Foundation

/// Resolves a return point for one sidebar scope without allowing an anchor
/// from another scope (or a deleted photo) to move the user unexpectedly.
nonisolated enum BrowsingAnchorRestorationPolicy {
    static func restoredAnchor(
        storedAnchor: String?,
        legacyAnchor: String?,
        hasStoredContexts: Bool,
        isVisible: (UUID) -> Bool
    ) -> String? {
        let candidate = storedAnchor ?? (hasStoredContexts ? nil : legacyAnchor)
        guard let candidate, let id = UUID(uuidString: candidate), isVisible(id) else { return nil }
        return id.uuidString
    }
}
