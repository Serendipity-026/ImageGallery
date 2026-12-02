import SwiftData
import SwiftUI

struct LibraryHealthCheckView: View {
    let modelContainer: ModelContainer

    @Environment(\.dismiss) private var dismiss
    @State private var report: LibraryHealthReport?
    @State private var operationTask: Task<Void, Never>?
    @State private var isRepairing = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?
    @State private var failedOperation: FailedOperation?
    @State private var pendingRepairCount: Int?

    private enum FailedOperation {
        case scan
        case repair
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            header

            Group {
                if operationTask != nil {
                    progress
                } else if let errorMessage {
                    failure(errorMessage)
                } else if let report {
                    results(report)
                } else {
                    EmptyStateView(
                        icon: "stethoscope",
                        title: Copy.libraryHealthTitle,
                        subtitle: Copy.libraryHealthReadOnlyNote,
                        style: .neutral,
                        useNativeStyle: true
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let statusMessage {
                Label(statusMessage, systemImage: "info.circle")
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                    .accessibilityIdentifier("libraryHealthStatus")
            }

            Divider()
            footer
        }
        .padding(Spacing.xl)
        .frame(width: 520, height: 340)
        .onDisappear { operationTask?.cancel() }
        .onChange(of: statusMessage) { _, message in
            if let message { AccessibilityAnnouncement.post(message) }
        }
        .onChange(of: errorMessage) { _, message in
            if let message {
                AccessibilityAnnouncement.post(
                    "\(Copy.libraryHealthFailed)。\(message)",
                    priority: .high
                )
            }
        }
        .alert(Copy.libraryHealthRepairConfirmTitle, isPresented: showingRepairConfirm) {
            Button(Copy.libraryHealthRepairConfirmAction) {
                startRepair()
            }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(Copy.libraryHealthRepairConfirmMessage(count: pendingRepairCount ?? 0))
        }
    }

    /// Native confirmation for an irreversible library mutation. Repairs run
    /// in one transaction, but a successful save cannot be auto-undone, so a
    /// second explicit step is required before any write begins.
    private var showingRepairConfirm: Binding<Bool> {
        Binding(
            get: { pendingRepairCount != nil },
            set: { if !$0 { pendingRepairCount = nil } }
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(Copy.libraryHealthTitle)
                .font(Typography.title)
            Text(Copy.libraryHealthSubtitle)
                .foregroundStyle(Surface.textSecondary)
        }
    }

    private var progress: some View {
        VStack(spacing: Spacing.md) {
            ProgressView()
                .controlSize(.large)
            Text(isRepairing ? Copy.libraryHealthRepairing : Copy.libraryHealthScanning)
                .foregroundStyle(Surface.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("libraryHealthProgress")
    }

    private func results(_ report: LibraryHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if report.issues.isEmpty {
                EmptyStateView(
                    icon: "checkmark.circle",
                    title: Copy.libraryHealthHealthy,
                    subtitle: Copy.libraryHealthHealthyDetail,
                    style: .neutral,
                    useNativeStyle: true
                )
                .accessibilityIdentifier("libraryHealthHealthy")
            } else {
                List(report.issues) { issue in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: issue.kind.isRepairable ? "wrench.and.screwdriver" : "exclamationmark.triangle")
                            .foregroundStyle(issue.kind.isRepairable ? Surface.textSecondary : Surface.warningOrange)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Copy.libraryHealthIssueTitle(issue.kind))
                            Text(issue.kind.isRepairable ? Copy.libraryHealthSafeRepair : Copy.libraryHealthManualAction)
                                .font(Typography.caption)
                                .foregroundStyle(Surface.textSecondary)
                            if let example = issue.examples.first {
                                Text(example)
                                    .font(Typography.captionMono)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        Spacer()
                        Text(issue.count, format: .number)
                            .foregroundStyle(Surface.textSecondary)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
                .listStyle(.inset)
                .accessibilityIdentifier("libraryHealthIssueList")
            }

            if report.repairableIssueCount > 0 {
                Text(Copy.libraryHealthRollbackNote)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
            }
        }
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(Typography.sectionIcon)
                .foregroundStyle(Surface.warningOrange)
            Text(Copy.libraryHealthFailed)
                .font(Typography.headline)
            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                // The fixed-height maintenance sheet keeps its recovery
                // action visible, while the complete filesystem or database
                // reason remains available when a long message is clipped.
                .fixedSize(horizontal: false, vertical: true)
                .help(message)
            Button(Copy.libraryHealthRetry, action: retryFailedOperation)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityIdentifier("libraryHealthRetry")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("libraryHealthFailure")
    }

    private var footer: some View {
        HStack {
            Text(Copy.libraryHealthReadOnlyNote)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .lineLimit(2)
            Spacer()
            if operationTask != nil {
                Button(Copy.cancel) { operationTask?.cancel() }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("libraryHealthCancel")
            } else if errorMessage != nil {
                // The failure view already owns the visible retry action.
                // Do not repeat a competing "Scan" control in the footer.
                doneButton(shortcut: .cancelAction)
            } else if let report, report.repairableIssueCount > 0 {
                Button(Copy.libraryHealthScan, action: startScan)
                    .sheetSecondaryActionStyle()
                    .accessibilityIdentifier("libraryHealthScan")
                // No .defaultAction: an accidental Return must never trigger
                // an irreversible repair. The confirmation alert owns the
                // explicit second step instead.
                Button(Copy.libraryHealthRepairAll) {
                    pendingRepairCount = report.repairableIssueCount
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("libraryHealthRepair")
                doneButton(shortcut: .cancelAction)
            } else if report != nil {
                Button(Copy.libraryHealthScan, action: startScan)
                    .sheetSecondaryActionStyle()
                    .accessibilityIdentifier("libraryHealthScan")
                doneButton(shortcut: .defaultAction)
            } else {
                Button(Copy.libraryHealthScan, action: startScan)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("libraryHealthScan")
                doneButton(shortcut: .cancelAction)
            }
        }
    }

    private func doneButton(shortcut: KeyboardShortcut) -> some View {
        Button(Copy.done) { dismiss() }
            .sheetSecondaryActionStyle()
            .keyboardShortcut(shortcut)
            .accessibilityIdentifier("libraryHealthDone")
    }

    private func startScan() {
        statusMessage = nil
        errorMessage = nil
        failedOperation = nil
        isRepairing = false
        operationTask = Task {
            defer { operationTask = nil }
            do {
                report = try await LibraryHealthService.scan(in: modelContainer.mainContext)
                announceReport()
            } catch is CancellationError {
                statusMessage = Copy.libraryHealthCancelled
            } catch {
                errorMessage = error.localizedDescription
                failedOperation = .scan
            }
        }
    }

    private func startRepair() {
        guard let report else { return }
        let kinds = Set(report.issues.map(\.kind).filter(\.isRepairable))
        isRepairing = true
        statusMessage = nil
        errorMessage = nil
        failedOperation = nil
        operationTask = Task {
            defer {
                operationTask = nil
                isRepairing = false
            }
            do {
                _ = try LibraryHealthService.repair(
                    kinds: kinds,
                    in: modelContainer.mainContext
                )
                self.report = try await LibraryHealthService.scan(in: modelContainer.mainContext)
                statusMessage = Copy.libraryHealthRepairComplete
            } catch is CancellationError {
                statusMessage = Copy.libraryHealthRepairCancelled
            } catch {
                errorMessage = error.localizedDescription
                failedOperation = .repair
            }
        }
    }

    private func retryFailedOperation() {
        switch failedOperation {
        case .repair where report != nil:
            startRepair()
        case .scan, .repair, nil:
            startScan()
        }
    }

    private func announceReport() {
        guard let report else { return }
        let message = report.issues.isEmpty
            ? Copy.libraryHealthHealthyDetail
            : Copy.a11yLibraryHealthIssuesFound(report.issues.count)
        AccessibilityAnnouncement.post(message)
    }
}
