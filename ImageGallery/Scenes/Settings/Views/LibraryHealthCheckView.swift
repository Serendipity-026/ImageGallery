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
        AppDialogScaffold(title: Copy.Feedback.libraryHealthTitle, message: Copy.Feedback.libraryHealthSubtitle, width: 520, height: 400) {
            VStack(alignment: .leading, spacing: Spacing.lg) {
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
                            title: Copy.Feedback.libraryHealthTitle,
                            subtitle: Copy.Feedback.libraryHealthReadOnlyNote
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
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.bottom, Spacing.lg)
        } footer: {
            footer
        }
        .onDisappear { operationTask?.cancel() }
        .onChange(of: statusMessage) { _, message in
            if let message { AccessibilityAnnouncement.post(message) }
        }
        .onChange(of: errorMessage) { _, message in
            if let message {
                AccessibilityAnnouncement.post(
                    "\(Copy.Feedback.libraryHealthFailed)。\(message)",
                    priority: .high
                )
            }
        }
        .sheet(isPresented: showingRepairConfirm) {
            AppConfirmationDialog(
                title: Copy.Feedback.libraryHealthRepairConfirmTitle,
                message: Copy.Feedback.libraryHealthRepairConfirmMessage(count: pendingRepairCount ?? 0),
                actionTitle: Copy.Feedback.libraryHealthRepairConfirmAction,
                onConfirm: startRepair
            )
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

    private var progress: some View {
        VStack(spacing: Spacing.md) {
            ProgressView()
                .controlSize(.large)
            Text(isRepairing ? Copy.Feedback.libraryHealthRepairing : Copy.Feedback.libraryHealthScanning)
                .foregroundStyle(Surface.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("libraryHealthProgress")
    }

    private func results(_ report: LibraryHealthReport) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if report.issues.isEmpty {
                EmptyStateView(
                    icon: "checkmark.circle",
                    title: Copy.Feedback.libraryHealthHealthy,
                    subtitle: Copy.Feedback.libraryHealthHealthyDetail
                )
                .accessibilityIdentifier("libraryHealthHealthy")
            } else {
                List(report.issues) { issue in
                    HStack(alignment: .top, spacing: Spacing.md) {
                        Image(systemName: issue.kind.isRepairable ? "wrench.and.screwdriver" : "exclamationmark.triangle")
                            .foregroundStyle(issue.kind.isRepairable ? Surface.textSecondary : Surface.warningOrange)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(Copy.Feedback.libraryHealthIssueTitle(issue.kind))
                            Text(issue.kind.isRepairable ? Copy.Feedback.libraryHealthSafeRepair : Copy.Feedback.libraryHealthManualAction)
                                .font(Typography.caption)
                                .foregroundStyle(Surface.textSecondary)
                            if let example = issue.examples.first {
                                Text(example)
                                    .font(Typography.captionMono)
                                    .foregroundStyle(Surface.textTertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .help(example)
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
                Text(Copy.Feedback.libraryHealthRollbackNote)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
            }
        }
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "exclamationmark.triangle")
                .font(Typography.sectionIcon)
                .foregroundStyle(Surface.warningOrange)
            Text(Copy.Feedback.libraryHealthFailed)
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
            Button(Copy.Feedback.libraryHealthRetry, action: retryFailedOperation)
                .sheetPrimaryActionStyle()
                .accessibilityIdentifier("libraryHealthRetry")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("libraryHealthFailure")
    }

    private var footer: some View {
        VStack(spacing: Spacing.sm) {
            Text(Copy.Feedback.libraryHealthReadOnlyNote)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            AppDialogActions {
                if operationTask != nil {
                    Button(Copy.Navigation.cancel) { operationTask?.cancel() }
                        .sheetSecondaryActionStyle()
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("libraryHealthCancel")
                } else if errorMessage != nil {
                    // The failure view already owns the visible retry action.
                    // Do not repeat a competing "Scan" control in the footer.
                    doneButton(shortcut: .cancelAction)
                } else if let report, report.repairableIssueCount > 0 {
                    Button(Copy.Feedback.libraryHealthScan, action: startScan)
                        .sheetSecondaryActionStyle()
                        .accessibilityIdentifier("libraryHealthScan")
                    // No .defaultAction: an accidental Return must never trigger
                    // an irreversible repair. The confirmation alert owns the
                    // explicit second step instead.
                    Button(Copy.Feedback.libraryHealthRepairAll) {
                        pendingRepairCount = report.repairableIssueCount
                    }
                    .sheetPrimaryActionStyle()
                    .accessibilityIdentifier("libraryHealthRepair")
                    doneButton(shortcut: .cancelAction)
                } else if report != nil {
                    Button(Copy.Feedback.libraryHealthScan, action: startScan)
                        .sheetSecondaryActionStyle()
                        .accessibilityIdentifier("libraryHealthScan")
                    doneButton(shortcut: .defaultAction)
                } else {
                    Button(Copy.Feedback.libraryHealthScan, action: startScan)
                        .sheetPrimaryActionStyle()
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("libraryHealthScan")
                    doneButton(shortcut: .cancelAction)
                }
            }
        }
    }

    private func doneButton(shortcut: KeyboardShortcut) -> some View {
        Button(Copy.Feedback.done) { dismiss() }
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
                statusMessage = Copy.Feedback.libraryHealthCancelled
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
                statusMessage = Copy.Feedback.libraryHealthRepairComplete
            } catch is CancellationError {
                statusMessage = Copy.Feedback.libraryHealthRepairCancelled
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
            ? Copy.Feedback.libraryHealthHealthyDetail
            : Copy.Accessibility.a11yLibraryHealthIssuesFound(report.issues.count)
        AccessibilityAnnouncement.post(message)
    }
}
