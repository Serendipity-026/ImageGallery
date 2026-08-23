import SwiftUI

/// Brief, non-interactive feedback for explicit viewer zoom commands.
struct PhotoViewerZoomFeedbackView: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(Typography.chromeIndex)
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(.thinMaterial, in: Capsule())
            .accessibilityLabel(Copy.zoomPopoverTitle)
            .accessibilityValue(text)
            .accessibilityIdentifier("viewerZoomFeedback")
            .transition(.opacity)
            .animation(
                Animations.resolved(Animations.chromeVisibility, reduceMotion: reduceMotion),
                value: text
            )
            .allowsHitTesting(false)
    }
}
