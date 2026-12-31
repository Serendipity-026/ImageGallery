import SwiftUI

extension ZoomablePhotoView {
    // MARK: - Loading / Failure

    @ViewBuilder
    func loadingView(containerSize: CGSize) -> some View {
        // The Viewer can temporarily become a narrow canvas while its
        // inspector changes presentation. Keep the loading placeholder inside
        // that canvas instead of clipping a fixed 360 × 240 rectangle at the
        // sides during the transition.
        let horizontalMargin = Spacing.xxl * 2
        let verticalMargin = Spacing.xxl * 2
        let previewWidth = min(360, max(0, containerSize.width - horizontalMargin))
        let previewHeight = min(
            min(240, max(0, containerSize.height - verticalMargin)),
            previewWidth * 2 / 3
        )
        VStack(spacing: Spacing.md) {
            RoundedRectangle(cornerRadius: Radius.md)
                .fill(Surface.textSecondary.opacity(0.08))
                .frame(width: previewWidth, height: previewHeight)
                .overlay {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityHidden(true)
                }
            Text(Copy.Feedback.viewerPreviewLoading)
                .font(Typography.body)
                .foregroundStyle(Surface.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    var failureView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangle)
                .font(Typography.heroBackdropIcon)
                .foregroundStyle(Surface.textSecondary)
            Text(Copy.Detail.detailLoadFailed)
                .font(Typography.body)
                .foregroundStyle(Surface.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                onRetry()
            } label: {
                HStack(spacing: Spacing.xsPlus) {
                    Image(systemName: IconNames.arrowClockwise)
                        .font(Typography.body)
                    Text(Copy.Feedback.immersiveRetry)
                        .font(Typography.body)
                }
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut("r", modifiers: [])
            .help(Copy.Feedback.viewerPreviewRetryHelp)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Spacing.xl)
    }
}


/// Owned only by a missing preview. A cache hit, failure or navigation
/// removes this view and cancels its pending indicator independently of decode.
struct DeferredPreviewIndicator<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var visible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if visible {
                content()
                    .accessibilityIdentifier("viewerPreviewLoading")
                    .transition(.opacity)
            }
        }
        .task {
            try? await Task.sleep(for: MotionTiming.previewIndicatorDelay)
            guard !Task.isCancelled else { return }
            withAnimation(Animations.resolved(Animations.imageReveal, reduceMotion: reduceMotion)) {
                visible = true
            }
        }
    }
}
