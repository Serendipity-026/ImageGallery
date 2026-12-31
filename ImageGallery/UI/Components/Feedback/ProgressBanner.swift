//
//  ProgressBanner.swift
//  ImageGallery
//
//  Shared lower feedback surface for import and export progress. Both flows
//  differ only in copy and accessibility identifiers, so the layout, progress
//  semantics, and cancellation control live here once.
//

import SwiftUI

/// Presentation values for `ProgressBanner`. Each flow maps its own progress
/// model into this value so the banner does not depend on feature types.
struct ProgressBannerContent: Equatable {
    /// Title shown while work is running.
    let title: String
    /// Title shown after the user asks to cancel.
    let cancellingTitle: String
    /// Cancel button title.
    let cancelTitle: String
    /// Secondary line with the item currently being processed, if any.
    let currentFilename: String?
    /// Determinate progress; nil while the flow is still preparing.
    let fraction: Double?
    let isCancelling: Bool
    /// Container accessibility identifier, retained per flow for UI tests.
    let accessibilityIdentifier: String
    /// Cancel button accessibility identifier, retained per flow for UI tests.
    let cancelAccessibilityIdentifier: String

    var accessibilityValue: String {
        let percentage = MaterialProgressTrack.normalized(fraction).map { $0.formatted(.percent.precision(.fractionLength(0))) }
        return [percentage, currentFilename].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var displayTitle: String {
        isCancelling ? cancellingTitle : title
    }
}

/// Lower feedback banner with a progress indicator, an optional filename, and a
/// cancel button. Import and export wrap it and supply their own copy.
struct ProgressBanner: View {
    let content: ProgressBannerContent
    let onCancel: () -> Void

    @Environment(\.inMessageCenter) private var inMessageCenter

    var body: some View {
        Group {
            if inMessageCenter {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    MessageHeading(type: .info) {
                        Text(content.displayTitle)
                    } controls: {
                        cancelControl
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        MaterialProgressTrack(fraction: content.fraction)
                        HStack {
                            if let filename = content.currentFilename, !filename.isEmpty {
                                Text(verbatim: filename).lineLimit(1).truncationMode(.middle).help(filename)
                            }
                            Spacer(minLength: 0)
                            if let value = MaterialProgressTrack.normalized(content.fraction) {
                                Text(value, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                            }
                        }
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                    }
                    .padding(.leading, FeedbackPresentationMetrics.detailInset)
                    .accessibilityHidden(true)
                }
            } else {
                standaloneBanner
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(content.displayTitle)
        .accessibilityValue(content.accessibilityValue)
        .accessibilityIdentifier(content.accessibilityIdentifier)
        .onChange(of: content.isCancelling) { _, isCancelling in
            if isCancelling {
                AccessibilityAnnouncement.post(content.cancellingTitle)
            }
        }
    }

    private var standaloneBanner: some View {
        ViewThatFits(in: .horizontal) {
            compactContent
                // A long filename is secondary context, but it must not
                // become an unreadable sliver beside the cancel control.
                .fixedSize(horizontal: true, vertical: false)
            stackedContent
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth, alignment: .leading)
        .feedbackSurface()
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.md) {
            progressIndicator
            progressContent
                .layoutPriority(1)
            Spacer(minLength: 0)
            cancelControl
        }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                progressIndicator
                progressContent
                    .layoutPriority(1)
            }
            cancelControl
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var progressIndicator: some View {
        VStack(spacing: Spacing.xxs) {
            MaterialProgressTrack(fraction: content.fraction)
            if let value = MaterialProgressTrack.normalized(content.fraction) {
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(Surface.textSecondary)
            }
        }
        .frame(width: 92)
        .accessibilityHidden(true)
    }

    private var progressContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(content.displayTitle)
                .font(Typography.body.weight(.semibold))
                .foregroundStyle(Surface.textPrimary)
            if let filename = content.currentFilename, !filename.isEmpty {
                Text(filename)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(filename)
            }
        }
    }

    @ViewBuilder
    private var cancelControl: some View {
        if !content.isCancelling {
            Button(content.cancelTitle, action: onCancel)
                .sheetSecondaryActionStyle()
                .accessibilityIdentifier(content.cancelAccessibilityIdentifier)
        }
    }
}
