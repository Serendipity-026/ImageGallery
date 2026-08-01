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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            Group {
                if operationTask != nil {
                    progress
                } else if let report {
                    results(report)
                } else {
                    ContentUnavailableView(
                        Copy.libraryHealthTitle,
                        systemImage: "stethoscope",
                        description: Text(Copy.libraryHealthReadOnlyNote)
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            footer
        }
        .padding(20)
        .frame(width: 520, height: 340)
        .onDisappear { operationTask?.cancel() }
        .alert(
            Copy.libraryHealthTitle,
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button(Copy.ok) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Copy.libraryHealthTitle)
                .font(.title2.weight(.semibold))
            Text(Copy.libraryHealthSubtitle)
                .foregroundStyle(.secondary)
        }
    }

    private var progress: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text(isRepairing ? Copy.libraryHealthRepairing : Copy.libraryHealthScanning)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("libraryHealthProgress")
    }

    private func results(_ report: LibraryHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if report.issues.isEmpty {
                ContentUnavailableView(
                    Copy.libraryHealthHealthy,
                    systemImage: "checkmark.circle",
                    description: Text(Copy.libraryHealthHealthyDetail)
                )
                .accessibilityIdentifier("libraryHealthHealthy")
            } else {
                List(report.issues) { issue in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: issue.kind.isRepairable ? "wrench.and.screwdriver" : "exclamationmark.triangle")
                            .foregroundStyle(issue.kind.isRepairable ? Color.secondary : Color.orange)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Copy.libraryHealthIssueTitle(issue.kind))
                            Text(issue.kind.isRepairable ? Copy.libraryHealthSafeRepair : Copy.libraryHealthManualAction)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let example = issue.examples.first {
                                Text(example)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        Spacer()
                        Text(issue.count, format: .number)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
                .listStyle(.inset)
                .accessibilityIdentifier("libraryHealthIssueList")
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if report.repairableIssueCount > 0 {
                Text(Copy.libraryHealthRollbackNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Text(Copy.libraryHealthReadOnlyNote)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
            if operationTask != nil {
                Button(Copy.cancel) { operationTask?.cancel() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("libraryHealthCancel")
            } else {
                Button(Copy.libraryHealthScan, action: startScan)
                    .accessibilityIdentifier("libraryHealthScan")
                if let report, report.repairableIssueCount > 0 {
                    Button(Copy.libraryHealthRepairAll, action: startRepair)
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("libraryHealthRepair")
                }
                Button(Copy.done) { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func startScan() {
        statusMessage = nil
        isRepairing = false
        operationTask = Task {
            defer { operationTask = nil }
            do {
                report = try await LibraryHealthService.scan(in: modelContainer.mainContext)
            } catch is CancellationError {
                // User cancellation leaves the previous report untouched.
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func startRepair() {
        guard let report else { return }
        let kinds = Set(report.issues.map(\.kind).filter(\.isRepairable))
        isRepairing = true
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
                // The service rolls back any unsaved mutations.
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
