import SwiftUI

/// Compact toolbar status for the unfiled and duplicate workspaces.
/// A short label and a monospaced count stay readable in a narrow window,
/// while the full sentence moves to the help and accessibility layers so no
/// information is lost when AppKit compresses toolbar items.
struct WorkspaceStatusBadge: View {
    let label: String
    let value: String
    let detail: String
    let accessibilityIdentifier: String

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(InkPalette.secondary)
                .lineLimit(1)
            Text(value)
                .font(Typography.caption)
                .monospacedDigit()
                .foregroundStyle(InkPalette.primary)
                .lineLimit(1)
        }
        .help(detail)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityLabel(label)
        .accessibilityValue(detail)
    }
}
