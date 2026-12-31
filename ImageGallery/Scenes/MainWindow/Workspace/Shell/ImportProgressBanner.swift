import SwiftUI

/// Shows active import progress and provides cancellation.
struct ImportProgressBanner: View {
    let progress: ImportProgress
    let onCancel: () -> Void

    var body: some View {
        ProgressBanner(
            content: ProgressBannerContent(
                title: progress.title,
                cancellingTitle: Copy.Library.importProgressCancelling,
                cancelTitle: Copy.Library.importProgressCancel,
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

extension ImportProgress {
    var title: String {
        if isCancelling { return Copy.Library.importProgressCancelling }
        switch phase {
        case .preparing: return Copy.Library.importProgressPreparing
        case .checkingDuplicates: return String(localized: "importProgressChecking", defaultValue: "正在检查重复文件")
        case .downloading: return String(localized: "importProgressDownloading", defaultValue: "正在下载文件")
        case .importing: break
        }
        guard total > 0 else { return Copy.Library.importProgressPreparing }
        return Copy.Library.importProgressSummary(current: current, total: total)
    }
}
