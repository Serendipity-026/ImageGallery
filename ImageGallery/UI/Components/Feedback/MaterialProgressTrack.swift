import SwiftUI

/// Read-only work progress. Unknown duration uses a spinner, never a fake 0%.
struct MaterialProgressTrack: View {
    let fraction: Double?
    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated static func normalized(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return min(1, max(0, value))
    }

    @ViewBuilder var body: some View {
        if let value = Self.normalized(fraction) {
            let strong = contrast == .increased || increaseContrastOverride
            ProgressView(value: value)
                .progressViewStyle(TrackStyle(strong: strong))
                .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
        } else {
            ProgressView().controlSize(.small)
        }
    }

    private struct TrackStyle: ProgressViewStyle {
        let strong: Bool

        func makeBody(configuration: Configuration) -> some View {
            GeometryReader { proxy in
                Capsule()
                    .fill(Surface.textSecondary.opacity(strong ? 0.75 : 0.32))
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(InkPalette.link)
                            .frame(width: proxy.size.width * (configuration.fractionCompleted ?? 0))
                    }
                    .clipShape(Capsule())
            }
            .frame(height: strong ? 5 : 4)
        }
    }
}
