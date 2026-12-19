import SwiftUI

/// Shared spacing for the photo browser and viewer chrome.
/// Content density can differ by purpose, but the edges and repeated control
/// spacing should feel like one native window rather than separate screens.
nonisolated enum PhotosChromeRhythm {
    /// The inline window title starts 20 pt inside the content split.
    static let workspaceInset = Spacing.xl
    /// Compact inspectors keep an independent 16 pt content margin.
    static let horizontalInset = Spacing.lg
    static let viewerBottomStackSpacing: CGFloat = 8
    static let viewerBottomInset: CGFloat = 24
    static let mediaPlaybackBottomInset: CGFloat = 16
    static let viewerBottomInteractionHeight: CGFloat = 80
    static let filmstripSurfaceInset: CGFloat = 6
    static let inspectorLabelWidth: CGFloat = 72
    static let panelActionHeight = LayoutMetrics.compactControlHeight
    static let inspectorRowSpacing = Spacing.sm
    static let inspectorSectionSpacing = Spacing.lg
    static let inspectorDividedSpacing = Spacing.xxl
}
