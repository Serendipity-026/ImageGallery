import SwiftUI

struct TriageWorkspaceHeader: View {
    let completed: Int
    let total: Int
    let remaining: Int
    let onContinue: () -> Void

    private var isComplete: Bool {
        total > 0 && remaining == 0
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: isComplete ? "checkmark.circle.fill" : "tray.full")
                .foregroundStyle(isComplete ? Color.green : Color.secondary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(isComplete ? Copy.triageWorkspaceComplete : Copy.triageWorkspaceTitle)
                    .font(.headline)

                HStack(spacing: Spacing.sm) {
                    Text(Copy.triageWorkspaceProgress(completed: completed, total: total))
                    if !isComplete {
                        Text(Copy.triageWorkspaceRemaining(remaining))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if total > 0 {
                ProgressView(value: Double(completed), total: Double(total))
                    .frame(minWidth: 120, maxWidth: 220)
                    .accessibilityLabel(Copy.triageWorkspaceTitle)
                    .accessibilityValue(Copy.triageWorkspaceProgress(completed: completed, total: total))
            }

            Spacer(minLength: Spacing.md)

            if remaining > 0 {
                Button(
                    completed == 0 ? Copy.triageWorkspaceStart : Copy.triageWorkspaceContinue,
                    action: onContinue
                )
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityIdentifier("triageWorkspaceContinue")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("triageWorkspaceHeader")
    }
}
