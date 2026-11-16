import SwiftUI

struct ImportSessionBanner: View {
    let report: ImportReport
    let onContinueOrganizing: (() -> Void)?
    let onDismiss: () -> Void

    @State private var showingDetails = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            compactContent
                // Keep the result summary readable before a narrow window
                // forces the prominent follow-up action into its text column.
                .fixedSize(horizontal: true, vertical: false)
            stackedContent
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .feedbackSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.importInboxTitle)
        .accessibilityValue(summary)
        .accessibilityIdentifier("importInboxBanner")
        .onAppear { AccessibilityAnnouncement.post(summary) }
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.md) {
            resultIcon
            summaryContent
                .layoutPriority(1)
            resultActions
            dismissControl
        }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                resultIcon
                summaryContent
                    .layoutPriority(1)
                Spacer(minLength: 0)
                dismissControl
            }
            resultActions
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var resultIcon: some View {
        Image(systemName: report.failedCount == 0 ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
            .foregroundStyle(report.failedCount == 0 ? Surface.success : Surface.warningOrange)
            .accessibilityHidden(true)
    }

    private var summaryContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(Copy.importInboxTitle)
                .font(Typography.headline)
            Text(summary)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var resultActions: some View {
        HStack(spacing: Spacing.sm) {
            Button(Copy.importInboxDetails) {
                showingDetails.toggle()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .popover(isPresented: $showingDetails, arrowEdge: .bottom) {
                detailsPopover
            }

            if let onContinueOrganizing {
                Button(Copy.importInboxContinueOrganizing, action: onContinueOrganizing)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .accessibilityIdentifier("importInboxContinueOrganizing")
            }
        }
    }

    private var dismissControl: some View {
        Button(action: onDismiss) {
            Image(systemName: IconNames.xmark)
                .font(Typography.caption.weight(.semibold))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        // A floating feedback surface has one quiet escape affordance.
        // Match the toast and persistent-error treatments so the icon does
        // not compete with the primary next-step button by inheriting the
        // accent color of a borderless control.
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("importInboxDismiss")
        .accessibilityLabel(Copy.importInboxDismiss)
        .help(Copy.importInboxDismiss)
    }

    private var summary: String {
        Copy.importInboxSummary(
            imported: report.importedCount,
            skipped: report.skippedCount,
            failed: report.failedCount
        )
    }

    private var detailsPopover: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(Copy.importInboxTitle)
                .font(Typography.headline)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.sm) {
                    ForEach(report.entries) { entry in
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Image(systemName: symbol(for: entry.outcome))
                                .foregroundStyle(color(for: entry.outcome))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(entry.filename)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .help(entry.filename)
                                Text(label(for: entry.outcome))
                                    .font(Typography.caption)
                                    .foregroundStyle(.secondary)
                                if let reason = entry.reason, !reason.isEmpty {
                                    Text(reason)
                                        .font(Typography.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .help(reason)
                                }
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: 360, height: 240)
        }
        .padding(PopoverMetrics.padding)
    }

    private func label(for outcome: ImportReport.Outcome) -> String {
        switch outcome {
        case .imported: Copy.importInboxImported
        case .skipped: Copy.importInboxSkipped
        case .failed: Copy.importInboxFailed
        case .cancelled: Copy.importInboxCancelled
        }
    }

    private func symbol(for outcome: ImportReport.Outcome) -> String {
        switch outcome {
        case .imported: "checkmark.circle.fill"
        case .skipped: "minus.circle.fill"
        case .failed: "exclamationmark.circle.fill"
        case .cancelled: "xmark.circle.fill"
        }
    }

    private func color(for outcome: ImportReport.Outcome) -> Color {
        switch outcome {
        case .imported: .green
        case .skipped, .cancelled: .secondary
        case .failed: .orange
        }
    }
}

/// A short-lived counterpart to the import result banner. Keeping progress in
/// the same lower context avoids a transient toast and makes cancellation
/// available without adding permanent toolbar chrome.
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
