import SwiftUI

/// Brief, non-interactive feedback for explicit viewer zoom commands.
struct PhotoViewerZoomFeedbackView: View {
    let text: String

    var body: some View {
        ZStack {
            // Reserve one three-digit percentage so Fit and 1:1 keep the same capsule.
            Text(verbatim: "800%").hidden().accessibilityHidden(true)
            Text(text)
                .transaction { $0.animation = nil }
                .accessibilityLabel(Copy.Accessibility.zoomPopoverTitle)
                .accessibilityValue(text)
                .accessibilityIdentifier("viewerZoomFeedback")
        }
        .font(Typography.chromeIndex)
        .foregroundStyle(Surface.textPrimary)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .viewerChromeCapsuleSurface()
        .transition(.opacity)
        .allowsHitTesting(false)
    }
}
