import SwiftUI

/// Shared vertical rhythm for the photo browser and viewer chrome.
/// Content density can differ by purpose, but the edges and repeated control
/// spacing should feel like one native window rather than separate screens.
nonisolated enum PhotosChromeRhythm {
    static let horizontalInset: CGFloat = 16
    static let workspaceBarHeight: CGFloat = 52
    static let compactContextBarMinimumHeight: CGFloat = 40
    static let viewerBottomStackSpacing: CGFloat = 8
    static let viewerBottomInset: CGFloat = 24
    static let viewerBottomInteractionHeight: CGFloat = 80
    static let filmstripSurfaceInset: CGFloat = 6
    static let inspectorRowSpacing: CGFloat = 8
    static let inspectorSectionSpacing: CGFloat = 16
}
