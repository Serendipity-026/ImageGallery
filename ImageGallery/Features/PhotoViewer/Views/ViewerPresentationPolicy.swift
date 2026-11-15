import CoreGraphics

/// The Viewer treats image area as the primary resource. These thresholds are
/// intentionally independent of the Library's split-view minimums so a
/// narrow Viewer can shed secondary chrome without changing the user's
/// persisted Library sidebar preference.
nonisolated enum ViewerPresentationPolicy {
    static let minimumCanvasWidth: CGFloat = 560
    /// The in-window floating card reserves both its content width and visual
    /// insets. Use that occupied width for the breakpoint so opening details
    /// never compresses the photo canvas below its visual minimum.
    static let inspectorCollapseWidth: CGFloat = minimumCanvasWidth + PhotoInfoInspectorMetrics.floatingDrawerWidth
    /// A drag-resize can report a few alternating widths around the boundary.
    /// Keep the current inspector presentation until the user crosses a small
    /// intentional band, rather than repeatedly moving the same information
    /// between a drawer and a native panel.
    static let inspectorPresentationHysteresis: CGFloat = 24
    /// Keep the sidebar only when the whole window can also carry the
    /// inspector and a usable canvas. This ordering makes the sidebar the
    /// first secondary surface to yield at narrower widths.
    static let sidebarCollapseWidth: CGFloat = inspectorCollapseWidth + 200

    static func shouldKeepSidebar(availableWidth: CGFloat, isCurrentlyVisible: Bool) -> Bool {
        guard isCurrentlyVisible, !availableWidth.isNaN else { return false }
        return availableWidth >= sidebarCollapseWidth
    }

    static func shouldShowInspector(
        availableWidth: CGFloat,
        isRequested: Bool,
        isCurrentlyShown: Bool? = nil
    ) -> Bool {
        guard isRequested, !availableWidth.isNaN else { return false }
        let threshold: CGFloat
        switch isCurrentlyShown {
        case true:
            threshold = inspectorCollapseWidth - inspectorPresentationHysteresis
        case false:
            threshold = inspectorCollapseWidth + inspectorPresentationHysteresis
        case nil:
            threshold = inspectorCollapseWidth
        }
        return availableWidth >= threshold
    }
}

enum ViewerPresentationContext: Equatable {
    case library
    case recentlyDeleted

    var permitsMetadataActions: Bool { self == .library }
}
