import SwiftUI

@MainActor
enum CollectionOverviewLayout {
    static let contentInset: CGFloat = Spacing.xl
    static let sectionSpacing: CGFloat = Spacing.xl
    static let searchWidth: CGFloat = 360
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

/// Shared title treatment for top-level collection management pages. Overview
/// pages may differ in their actions, but their title baseline and supporting
/// copy should not drift as new management surfaces are added.
struct CollectionOverviewHeader<Actions: View>: View {
    let title: String
    let showsTitle: Bool
    let subtitle: String?
    @ViewBuilder let actions: () -> Actions

    init(
        title: String,
        showsTitle: Bool = true,
        subtitle: String? = nil,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.showsTitle = showsTitle
        self.subtitle = subtitle
        self.actions = actions
    }

    var body: some View {
        Group {
            if showsTitle || subtitle != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.lg) {
                        titleAndSubtitle
                        Spacer(minLength: Spacing.lg)
                        actionRow
                    }
                    // Let ViewThatFits measure the title and action group at
                    // their natural widths. Without this, the HStack keeps
                    // compressing the explanatory copy and never yields to
                    // the calmer two-row layout in a narrow window.
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        titleAndSubtitle
                        actionRow
                    }
                }
            } else {
                HStack {
                    Spacer(minLength: 0)
                    actionRow
                }
            }
        }
    }

    @ViewBuilder
    private var titleAndSubtitle: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if showsTitle {
                Text(title)
                    .font(.title2.weight(.semibold))
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .layoutPriority(1)
    }

    private var actionRow: some View {
        HStack(spacing: Spacing.sm) {
            actions()
        }
    }
}

/// Uses one compact search treatment across collection-management pages so
/// its width, focus target, and visual rhythm do not vary by entry point.
struct CollectionOverviewSearchField: View {
    let prompt: String
    let accessibilityIdentifier: String
    @Binding var text: String

    var body: some View {
        TextField(prompt, text: $text)
            .textFieldStyle(.roundedBorder)
            .frame(maxWidth: CollectionOverviewLayout.searchWidth)
            .accessibilityIdentifier(accessibilityIdentifier)
    }
}
