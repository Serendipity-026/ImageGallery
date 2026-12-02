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
        let normalizedProgress = min(max(viewModel.loadProgress, 0), 1)
        VStack(spacing: Spacing.md) {
            RoundedRectangle(cornerRadius: Radius.md)
                .fill(Surface.textSecondary.opacity(0.08))
                .frame(width: previewWidth, height: previewHeight)
                .overlay {
                    if normalizedProgress > 0 {
                        ProgressView(value: normalizedProgress)
                            .progressViewStyle(.linear)
                            .frame(width: min(180, previewWidth * 0.6))
                            .accessibilityLabel(Copy.viewerPreviewLoading)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(Copy.viewerPreviewLoading)
                    }
                }
            Text(Copy.viewerPreviewLoading)
                .font(Typography.body)
                .foregroundStyle(Surface.textSecondary)
            if normalizedProgress > 0 {
                Text(normalizedProgress, format: .percent.precision(.fractionLength(0)))
                    .font(Typography.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                    // Loading progress can update frequently. Under Reduce
                    // Motion, update the value directly instead of making
                    // every percentage tick roll through the text glyphs.
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    var failureView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangle)
                .font(Typography.heroBackdropIcon)
                .foregroundStyle(Surface.textSecondary)
            Text(Copy.detailLoadFailed)
                .font(Typography.body)
                .foregroundStyle(Surface.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                onRetry()
            } label: {
                HStack(spacing: Spacing.xsPlus) {
                    Image(systemName: IconNames.arrowClockwise)
                        .font(.system(size: 13, weight: .medium))
                    Text(Copy.immersiveRetry)
                        .font(Typography.body)
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: [])
            .help(Copy.viewerPreviewRetryHelp)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Spacing.xl)
    }
}

