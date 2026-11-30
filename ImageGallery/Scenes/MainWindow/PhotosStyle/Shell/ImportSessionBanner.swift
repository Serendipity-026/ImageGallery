import SwiftUI

/// Shows active import progress and provides cancellation.
struct ImportProgressBanner: View {
    let progress: ImportProgress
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
        .accessibilityLabel(progress.isCancelling ? Copy.importProgressCancelling : progress.title)
        .accessibilityValue(progress.currentFilename ?? "")
        .accessibilityIdentifier("importProgressBanner")
        .onChange(of: progress.isCancelling) { _, isCancelling in
            if isCancelling {
                AccessibilityAnnouncement.post(Copy.importProgressCancelling)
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
            Text(progress.isCancelling ? Copy.importProgressCancelling : progress.title)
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
            Button(Copy.importProgressCancel, action: onCancel)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("importProgressCancel")
        }
    }
}

private extension ImportProgress {
    var title: String {
        guard total > 0 else { return Copy.importProgressPreparing }
        return Copy.importProgressSummary(current: current, total: total)
    }
}
