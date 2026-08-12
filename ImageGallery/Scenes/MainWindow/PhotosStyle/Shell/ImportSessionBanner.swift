import SwiftUI

struct ImportSessionBanner: View {
    let report: ImportReport
    let onContinueOrganizing: (() -> Void)?
    let onDismiss: () -> Void

    @State private var showingDetails = false

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: report.failedCount == 0 ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(report.failedCount == 0 ? Color.green : Color.orange)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(Copy.importInboxTitle)
                    .font(.headline)
                Text(
                    Copy.importInboxSummary(
                        imported: report.importedCount,
                        skipped: report.skippedCount,
                        failed: report.failedCount
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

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

            Button(Copy.importInboxDismiss, action: onDismiss)
                .buttonStyle(.borderless)
                .controlSize(.small)
                .accessibilityIdentifier("importInboxDismiss")
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6))
        }
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.importInboxTitle)
        .accessibilityValue(summary)
        .accessibilityIdentifier("importInboxBanner")
        .onAppear { AccessibilityAnnouncement.post(summary) }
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
                .font(.headline)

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
                                Text(label(for: entry.outcome))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let reason = entry.reason, !reason.isEmpty {
                                    Text(reason)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }
                    }
                }
            }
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
        HStack(spacing: Spacing.md) {
            ProgressView(value: progress.total > 0 ? progress.fraction : nil)
                .controlSize(.small)
                .frame(width: 92)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(progress.isCancelling ? Copy.importProgressCancelling : progress.title)
                    .font(.headline)
                if let filename = progress.currentFilename, !filename.isEmpty {
                    Text(filename)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            if !progress.isCancelling {
                Button(Copy.importProgressCancel, action: onCancel)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("importProgressCancel")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6))
        }
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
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
}

private extension ImportProgress {
    var title: String {
        guard total > 0 else { return Copy.importProgressPreparing }
        return Copy.importProgressSummary(current: current, total: total)
    }
}
