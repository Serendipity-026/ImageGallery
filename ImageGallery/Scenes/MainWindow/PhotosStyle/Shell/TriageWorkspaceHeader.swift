import SwiftUI

struct TriageWorkspaceHeader: View {
    let completed: Int
    let total: Int
    let remaining: Int
    let onContinue: () -> Void
    let showsDivider: Bool

    init(
        completed: Int,
        total: Int,
        remaining: Int,
        showsDivider: Bool = true,
        onContinue: @escaping () -> Void
    ) {
        self.completed = completed
        self.total = total
        self.remaining = remaining
        self.showsDivider = showsDivider
        self.onContinue = onContinue
    }

    private var isComplete: Bool {
        total > 0 && remaining == 0
    }

    var body: some View {
        ContextWorkspaceHeader(
            icon: isComplete ? "checkmark.circle.fill" : "tray.full",
            iconColor: isComplete ? .green : .secondary,
            title: isComplete ? Copy.triageWorkspaceComplete : Copy.triageWorkspaceTitle,
            detail: detail,
            progress: total > 0 ? Double(completed) / Double(total) : nil,
            progressAccessibilityValue: Copy.triageWorkspaceProgress(
                completed: completed,
                total: total
            ),
            actionTitle: remaining > 0
                ? (completed == 0 ? Copy.triageWorkspaceStart : Copy.triageWorkspaceContinue)
                : nil,
            actionIdentifier: "triageWorkspaceContinue",
            showsDivider: showsDivider,
            onAction: onContinue
        )
        .accessibilityIdentifier("triageWorkspaceHeader")
    }

    private var detail: String {
        let progress = Copy.triageWorkspaceProgress(completed: completed, total: total)
        guard !isComplete else { return progress }
        return "\(progress) · \(Copy.triageWorkspaceRemaining(remaining))"
    }
}
