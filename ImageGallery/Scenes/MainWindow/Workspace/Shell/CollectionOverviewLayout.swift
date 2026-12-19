import SwiftUI

@MainActor
enum CollectionOverviewLayout {
    static let contentInset = PhotosChromeRhythm.workspaceInset
    static let sectionSpacing: CGFloat = Spacing.xl
    /// Albums and Tags share the same empty-state measure so sidebar
    /// navigation does not make the page's visual center jump.
    static let emptyStateMinimumHeight: CGFloat = 280
}

@MainActor
enum CollectionOverviewCardLayout {
    static let minimumWidth: CGFloat = 150
    static let maximumWidth: CGFloat = 220
    static let spacing: CGFloat = Spacing.lg
}
