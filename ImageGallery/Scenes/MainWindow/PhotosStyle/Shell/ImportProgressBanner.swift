import SwiftUI

/// Shows active import progress and provides cancellation.
struct ImportProgressBanner: View {
    let progress: ImportProgress
    let onCancel: () -> Void

    var body: some View {
        ProgressBanner(
            content: ProgressBannerContent(
                title: progress.title,
                cancellingTitle: Copy.importProgressCancelling,
                cancelTitle: Copy.importProgressCancel,
                currentFilename: progress.currentFilename,
                fraction: progress.total > 0 ? progress.fraction : nil,
                isCancelling: progress.isCancelling,
                accessibilityIdentifier: "importProgressBanner",
                cancelAccessibilityIdentifier: "importProgressCancel"
            ),
            onCancel: onCancel
        )
    }
}

private extension ImportProgress {
    var title: String {
        guard total > 0 else { return Copy.importProgressPreparing }
        return Copy.importProgressSummary(current: current, total: total)
    }
}
