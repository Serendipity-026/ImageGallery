//
//  StorageErrorBanner.swift
//  ImageGallery
//
//  Persistent storage-error banner with retry and dismiss actions.
//

import SwiftUI

struct StorageErrorBanner: View {
    let message: String
    let onRetry: () -> Void
    let onDismiss: () -> Void
    var title = Copy.Feedback.storageUnavailableTitle
    var retryTitle = Copy.Feedback.storageRetry

    @Environment(\.inMessageCenter) private var inMessageCenter

    var body: some View {
        Group {
            if inMessageCenter {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    MessageHeading(type: .error) {
                        Text(title)
                    } controls: {
                        retryControl
                        dismissControl
                    }
                    Text(verbatim: message)
                        .font(Typography.supportingText)
                        .foregroundStyle(Surface.textSecondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, FeedbackPresentationMetrics.detailInset)
                }
            } else {
                standaloneBanner
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityValue(message)
    }

    private var standaloneBanner: some View {
        ViewThatFits(in: .horizontal) {
            compactContent
                // A persistent failure may carry an extended filesystem
                // reason. Prefer the stacked treatment before a narrow
                // window compresses that reason between the two controls.
                .fixedSize(horizontal: true, vertical: false)
            stackedContent
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.md)
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth, alignment: .leading)
        .feedbackSurface(tone: .critical)
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.sm) {
            errorIcon
            messageContent
            // Keep the cause readable before the banner yields width to its
            // trailing controls.
            .layoutPriority(1)
            Spacer(minLength: Spacing.sm)
            retryControl
            dismissControl
        }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                errorIcon
                messageContent
                    .layoutPriority(1)
                Spacer(minLength: 0)
                dismissControl
            }
            retryControl
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var errorIcon: some View {
        Image(systemName: IconNames.exclamationmarkTriangleFill)
            .foregroundStyle(InkPalette.errorInk)
            .font(Typography.title3)
    }

    private var messageContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title)
                .font(Typography.body.weight(.semibold))
                .foregroundStyle(Surface.textPrimary)
            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .lineLimit(3)
                .help(message)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var retryControl: some View {
        Button {
            onRetry()
        } label: {
            Label(retryTitle, systemImage: IconNames.arrowClockwise)
                .font(Typography.caption.weight(.medium))
        }
        .sheetSecondaryActionStyle()
        .help(retryTitle)
        .accessibilityIdentifier("storageErrorRetry")
    }

    private var dismissControl: some View {
        FeedbackCloseButton(identifier: "storageErrorDismiss", action: onDismiss)
    }
}
