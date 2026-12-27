import SwiftUI

struct LocalVisionSection: View {
    let input: VisionInput
    let cache: LocalVisionCache
    @State private var request: UUID?
    @State private var result: LocalVisionResult?
    @State private var failed = false

    var body: some View {
        InspectorSection(title: Copy.visionTitle, divided: true) {
            if let result {
                readout(Copy.visionScore, result.score.formatted(.number.precision(.fractionLength(3))))
                    .accessibilityIdentifier("visionScore")
                readout(Copy.visionEdge, percent(result.signals.edge))
                readout(Copy.visionShadows, percent(result.signals.shadows))
                readout(Copy.visionHighlights, percent(result.signals.highlights))
                note(max(result.width, result.height) < 512 ? Copy.visionSmall : Copy.visionHint)
            } else if failed {
                note(Copy.visionFailed)
            } else {
                note(request == nil ? Copy.visionPrivacy : Copy.visionRunning)
            }
            if request != nil {
                FormActionButton(Copy.cancel, emphasis: .secondary) { request = nil }
                    .accessibilityIdentifier("visionCancel")
            } else {
                if result == nil {
                    FormActionButton(Copy.visionStart, emphasis: .secondary) {
                        failed = false
                        request = UUID()
                    }
                    .accessibilityIdentifier("visionStart")
                } else {
                    FormActionButton(Copy.visionClear, emphasis: .secondary) {
                        Task {
                            await cache.clear()
                            result = nil
                        }
                    }
                    .accessibilityIdentifier("visionClear")
                }
            }
        }
        .task(id: request, priority: .utility) {
            guard let ticket = request else { return }
            do {
                let analysis = try await cache.analyze(input)
                guard !Task.isCancelled, ticket == request else { return }
                result = analysis
            } catch {
                guard !Task.isCancelled, ticket == request else { return }
                failed = true
            }
            request = nil
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Typography.panelSupporting)
            .foregroundStyle(Surface.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(1)))
    }

    private func readout(_ label: String, _ value: String) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(label).font(Typography.panelFieldLabel).foregroundStyle(Surface.textSecondary)
            InspectorReadout(value: value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
