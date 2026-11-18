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
        ViewThatFits(in: .horizontal) {
            compactContent
                // A long filename is secondary context, but it must not
                // become an unreadable sliver beside the cancel control.
                .fixedSize(horizontal: true, vertical: false)
            stackedContent
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .feedbackSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(progress.isCancelling ? Copy.exportProgressCancelling : title)
        .accessibilityValue(progress.currentFilename ?? "")
        .accessibilityIdentifier("exportProgressBanner")
        .onChange(of: progress.isCancelling) { _, isCancelling in
            if isCancelling {
                AccessibilityAnnouncement.post(Copy.exportProgressCancelling)
            }
        }
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.md) {
            progressIndicator
            progressContent
                .layoutPriority(1)
            Spacer(minLength: 0)
            cancelControl
        }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                progressIndicator
                progressContent
                    .layoutPriority(1)
            }
            cancelControl
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var progressIndicator: some View {
        ProgressView(value: progress.total > 0 ? progress.fraction : nil)
            .controlSize(.small)
            .frame(width: 92)
            .accessibilityHidden(true)
    }

    private var progressContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(progress.isCancelling ? Copy.exportProgressCancelling : title)
                .font(Typography.headline)
            if let filename = progress.currentFilename, !filename.isEmpty {
                Text(filename)
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(filename)
            }
        }
    }

    @ViewBuilder
    private var cancelControl: some View {
        if !progress.isCancelling {
            Button(Copy.cancel, action: onCancel)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("exportProgressCancel")
        }
    }

    private var title: String {
        Copy.exportProgressSummary(current: progress.current, total: progress.total)
    }
}
