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
        HStack(spacing: Spacing.sm) {
            Image(systemName: IconNames.exclamationmarkTriangleFill)
                .foregroundStyle(.white)
                .font(Typography.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.storageUnavailableTitle)
                    .font(Typography.body.weight(.semibold))
                    .foregroundStyle(.white)
                Text(message)
                    .font(Typography.caption)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            Spacer(minLength: Spacing.sm)
            Button {
                onRetry()
            } label: {
                Label(Copy.storageRetry, systemImage: IconNames.arrowClockwise)
                    .font(Typography.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.sm)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.xs)
                            .fill(.white.opacity(0.18))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.xs)
                            .stroke(.white.opacity(0.25), lineWidth: BorderWidth.hairline)
                    )
            }
            .buttonStyle(.plain)
            .help(Copy.storageRetry)
            Button {
                onDismiss()
            } label: {
                Image(systemName: IconNames.xmark)
                    .font(Typography.chromeCloseIcon)
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.toastCloseHelp)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(.red.opacity(0.95), in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(.white.opacity(0.15), lineWidth: BorderWidth.hairline)
        )
        .padding(.horizontal, Spacing.lg)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
