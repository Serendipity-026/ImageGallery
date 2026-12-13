//
//  EmptyStateView+Body.swift
//  ImageGallery
//
//  Rendering helpers for native and custom empty states.
//

import SwiftUI
import AppKit

extension EmptyStateView {

    /// Native macOS empty-state layout.
    var nativeBody: some View {
        ContentUnavailableView {
            if showAppIcon, let appIcon = NSApp.applicationIconImage {
                Label {
                    Text(title)
                } icon: {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 64, height: 64)
                }
                .foregroundStyle(Surface.textPrimary)
            } else {
                Label(title, systemImage: icon)
                    .foregroundStyle(Surface.textPrimary)
            }
        } description: {
            if let subtitle {
                Text(subtitle)
                    .font(Typography.body)
                    .foregroundStyle(Surface.textSecondary)
            }
        } actions: {
            actionButtons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func actionLabel(_ action: Action) -> some View {
        if let systemImage = action.systemImage {
            Label(action.label, systemImage: systemImage)
        } else {
            Text(action.label)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        if primaryAction != nil || secondaryAction != nil {
            ViewThatFits(in: .horizontal) {
                actionButtonRow
                    // Avoid shrinking two action labels into each other in a
                    // compact split-view column. The fallback keeps the same
                    // system buttons but lets them breathe vertically.
                    .fixedSize(horizontal: true, vertical: false)
                actionButtonColumn
            }
        }
    }

    private var actionButtonRow: some View {
        HStack(spacing: Spacing.sm) {
            secondaryActionButton
            primaryActionButton
        }
    }

    private var actionButtonColumn: some View {
        VStack(spacing: Spacing.sm) {
            secondaryActionButton
            primaryActionButton
        }
    }

    @ViewBuilder
    private var secondaryActionButton: some View {
        if let secondaryAction {
            Button(action: secondaryAction.onTap) {
                actionLabel(secondaryAction)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
        }
    }

    @ViewBuilder
    private var primaryActionButton: some View {
        if let primaryAction {
            Button(action: primaryAction.onTap) {
                actionLabel(primaryAction)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .modifier(EmptyStateViewPrimaryActionShortcut(shortcut: primaryActionShortcut))
        }
    }

    // MARK: - Shortcut Modifier
}

/// Applies a keyboard shortcut only when the caller provides one.
private struct EmptyStateViewPrimaryActionShortcut: ViewModifier {
    let shortcut: KeyboardShortcut?
    func body(content: Content) -> some View {
        if let shortcut {
            content.keyboardShortcut(shortcut)
        } else {
            content
        }
    }
}
