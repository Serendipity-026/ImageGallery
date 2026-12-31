//
//  ExportProgressBanner.swift
//  ImageGallery
//
//  Short-lived batch export progress in the same lower feedback context as
//  the import progress banner, so cancellation stays available without adding
//  permanent toolbar chrome.
//

import SwiftUI

struct ExportProgressBanner: View {
    let progress: ExportProgress
    let onCancel: () -> Void

    var body: some View {
        ProgressBanner(
            content: ProgressBannerContent(
                title: Copy.Batch.exportProgressSummary(current: progress.current, total: progress.total),
                cancellingTitle: Copy.Batch.exportProgressCancelling,
                cancelTitle: Copy.Navigation.cancel,
                currentFilename: progress.currentFilename,
                fraction: progress.total > 0 ? progress.fraction : nil,
                isCancelling: progress.isCancelling,
                accessibilityIdentifier: "exportProgressBanner",
                cancelAccessibilityIdentifier: "exportProgressCancel"
            ),
            onCancel: onCancel
        )
    }
}
