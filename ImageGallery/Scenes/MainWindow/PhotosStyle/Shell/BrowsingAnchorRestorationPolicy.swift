import Foundation

/// Resolves a return point for one sidebar scope without allowing an anchor
/// from another scope (or a deleted photo) to move the user unexpectedly.
nonisolated enum BrowsingAnchorRestorationPolicy {
    static func restoredAnchor(
        storedAnchor: String?,
        legacyAnchor: String?,
        hasStoredContexts: Bool,
        visiblePhotoIDs: Set<String>
    ) -> String? {
        let candidate = storedAnchor ?? (hasStoredContexts ? nil : legacyAnchor)
        guard let candidate, visiblePhotoIDs.contains(candidate) else { return nil }
        return candidate
    }
}
