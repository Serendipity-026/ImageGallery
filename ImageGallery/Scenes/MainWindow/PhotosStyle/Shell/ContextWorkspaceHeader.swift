import SwiftUI

/// Shared compact header for collection-level workflows such as triage and
/// duplicate review. Keeping the layout contract here prevents switching
/// sidebar destinations from moving the content baseline.
struct ContextWorkspaceHeader: View {
    enum Layout {
        static let height: CGFloat = 52
        static let progressMinimumWidth: CGFloat = 120
        static let progressMaximumWidth: CGFloat = 220
    }

    let icon: String
    let iconColor: Color
    let title: String
    let detail: String
    let progress: Double?
    let progressAccessibilityValue: String?
    let actionTitle: String?
    let actionEnabled: Bool
    let actionIdentifier: String?
    let onAction: () -> Void

    init(
        icon: String,
        iconColor: Color = .secondary,
        title: String,
        detail: String,
        progress: Double? = nil,
        progressAccessibilityValue: String? = nil,
        actionTitle: String? = nil,
        actionEnabled: Bool = true,
        actionIdentifier: String? = nil,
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
        self.onAction = onAction
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .frame(width: Spacing.lg)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let progress {
                ProgressView(value: min(max(progress, 0), 1))
                    .frame(
                        minWidth: Layout.progressMinimumWidth,
                        maxWidth: Layout.progressMaximumWidth
                    )
                    .accessibilityLabel(title)
                    .accessibilityValue(progressAccessibilityValue ?? detail)
            }

            Spacer(minLength: Spacing.md)

            if let actionTitle {
                Button(actionTitle, action: onAction)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(!actionEnabled)
                    .accessibilityIdentifier(actionIdentifier ?? "")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .frame(height: Layout.height)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .accessibilityElement(children: .contain)
    }
}
