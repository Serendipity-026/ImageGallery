import SwiftUI

struct LocalVisionSection: View {
    let input: VisionInput
    let cache: LocalVisionCache
    @State private var request: UUID?
    @State private var result: LocalVisionResult?
    @State private var failed = false

    var body: some View {
        InspectorSection(title: Copy.LocalVision.visionTitle, divided: true) {
            if let result {
                readout(Copy.LocalVision.visionScore, result.score.formatted(.number.precision(.fractionLength(3))))
                    .accessibilityIdentifier("visionScore")
                readout(Copy.LocalVision.visionEdge, percent(result.signals.edge))
                readout(Copy.LocalVision.visionShadows, percent(result.signals.shadows))
                readout(Copy.LocalVision.visionHighlights, percent(result.signals.highlights))
                note(max(result.width, result.height) < 512 ? Copy.LocalVision.visionSmall : Copy.LocalVision.visionHint)
            } else if failed {
                note(Copy.LocalVision.visionFailed)
            } else {
                note(request == nil ? Copy.LocalVision.visionPrivacy : Copy.LocalVision.visionRunning)
            }
            if request != nil {
                FormActionButton(Copy.Navigation.cancel, emphasis: .secondary) { request = nil }
                    .accessibilityIdentifier("visionCancel")
            } else {
                if result == nil {
                    FormActionButton(Copy.LocalVision.visionStart, emphasis: .secondary) {
                        failed = false
                        request = UUID()
                    }
                    .accessibilityIdentifier("visionStart")
                } else {
                    FormActionButton(Copy.LocalVision.visionClear, emphasis: .secondary) {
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
