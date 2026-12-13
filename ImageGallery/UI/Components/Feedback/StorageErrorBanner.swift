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

    var body: some View {
        ViewThatFits(in: .horizontal) {
            compactContent
                // A persistent failure may carry an extended filesystem
                // reason. Prefer the stacked treatment before a narrow
                // window compresses that reason between the two controls.
                .fixedSize(horizontal: true, vertical: false)
            stackedContent
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .feedbackSurface(tone: .critical)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.storageUnavailableTitle)
        .accessibilityValue(message)
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.sm) {
            errorIcon
            messageContent
            // Keep the cause readable before the banner yields width to its
            // trailing controls. The retry action remains a native compact
            // button and does not become an ambiguous wrapped text link.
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
            .foregroundStyle(Surface.error)
            .font(Typography.title3)
    }

    private var messageContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(Copy.storageUnavailableTitle)
                .font(Typography.body.weight(.semibold))
                .foregroundStyle(Surface.textPrimary)
            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var retryControl: some View {
        Button {
            onRetry()
        } label: {
            Label(Copy.storageRetry, systemImage: IconNames.arrowClockwise)
                .font(Typography.caption.weight(.medium))
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(Copy.storageRetry)
    }

    private var dismissControl: some View {
        Button {
            onDismiss()
        } label: {
            Image(systemName: IconNames.xmark)
                .font(Typography.caption.weight(.semibold))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        // Keep the escape affordance visually quiet and consistent with the
        // transient toast and import-result feedback surfaces.
        .buttonStyle(.plain)
        .foregroundStyle(Surface.textSecondary)
        .help(Copy.toastCloseHelp)
        .accessibilityIdentifier("storageErrorDismiss")
        .accessibilityLabel(Copy.toastCloseHelp)
    }
}
