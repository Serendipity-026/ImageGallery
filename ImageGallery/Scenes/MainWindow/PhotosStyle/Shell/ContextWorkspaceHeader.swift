import SwiftUI

/// Shared compact header for collection-level workflows such as triage and
/// duplicate review. Keeping the layout contract here prevents switching
/// sidebar destinations from moving the content baseline.
struct ContextWorkspaceHeader: View {
    enum Layout {
        static let height: CGFloat = PhotosChromeRhythm.workspaceBarHeight
        static let progressMinimumWidth: CGFloat = 120
        static let progressMaximumWidth: CGFloat = 220
    }

    let icon: String
    let iconColor: Color
    /// Content titles are optional when the NavigationSplitView already owns
    /// the page title. Workflow headers can then present just their local
    /// status without repeating the same label one row lower.
    let title: String?
    let detail: String
    let progress: Double?
    let progressAccessibilityValue: String?
    let actionTitle: String?
    let actionEnabled: Bool
    let actionIdentifier: String?
    let onAction: () -> Void
    let showsDivider: Bool

    init(
        icon: String,
        iconColor: Color = .secondary,
        title: String? = nil,
        detail: String,
        progress: Double? = nil,
        progressAccessibilityValue: String? = nil,
        actionTitle: String? = nil,
        actionEnabled: Bool = true,
        actionIdentifier: String? = nil,
        showsDivider: Bool = true,
        onAction: @escaping () -> Void = {}
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.title = title
        self.detail = detail
        self.progress = progress
        self.progressAccessibilityValue = progressAccessibilityValue
        self.actionTitle = actionTitle
        self.actionEnabled = actionEnabled
        self.actionIdentifier = actionIdentifier
        self.showsDivider = showsDivider
        self.onAction = onAction
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            regularContent
                // Keep the complete one-line hierarchy at its natural width.
                // When that no longer fits, use the compact layout instead of
                // squeezing the status text between a progress indicator and
                // the current workflow action.
                .fixedSize(horizontal: true, vertical: false)
            compactContent
        }
        .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
        .frame(minHeight: Layout.height)
        .background(.bar)
        .overlay(alignment: .bottom) {
            if showsDivider { Divider() }
        }
        .accessibilityElement(children: .contain)
    }

    private var regularContent: some View {
        HStack(spacing: Spacing.md) {
            leadingContent

            if let progress {
                progressView(progress)
            }

            Spacer(minLength: Spacing.md)

            actionControl
        }
    }

    /// A narrow content column preserves the title, detail and action on the
    /// first row, then gives progress its own stable measure. This avoids a
    /// sudden change in action hierarchy while keeping the status readable.
    private var compactContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.md) {
                leadingContent
                    .layoutPriority(1)
                Spacer(minLength: Spacing.sm)
                actionControl
            }

            if let progress {
                progressView(progress)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    private var leadingContent: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .frame(width: Spacing.lg)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                if let title {
                    Text(title)
                        .font(.headline)
                        .lineLimit(1)
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        // The compact workspace bar intentionally remains one line high for
        // its status text. Preserve the full task context on hover when a
        // long localized title or count must truncate beside the action.
        .help(statusHelp)
    }

    private var statusHelp: String {
        [title, detail]
            .compactMap { $0 }
            .joined(separator: "\n")
    }

    private func progressView(_ progress: Double) -> some View {
        ProgressView(value: min(max(progress, 0), 1))
            .frame(
                minWidth: Layout.progressMinimumWidth,
                maxWidth: Layout.progressMaximumWidth
            )
            .accessibilityLabel(title ?? detail)
            .accessibilityValue(progressAccessibilityValue ?? detail)
    }

    @ViewBuilder
    private var actionControl: some View {
        if let actionTitle {
            Button(actionTitle, action: onAction)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!actionEnabled)
                .accessibilityIdentifier(actionIdentifier ?? "")
        }
    }
}
