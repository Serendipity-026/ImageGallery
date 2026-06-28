//
//  StorageErrorBanner.swift
//  ImageGallery
//
//  V6.95.38 (comprehensive audit K.1.2): 存储错误 banner
//
//  背景: ContentViewModel.storageErrorMessage 在 onAppear 写入 (checkStorage),
//  但 grep 全 project 0 view 消费 — 用户完全看不到存储错误 (data loss 风险)
//
//  设计:
//  - 类似 ToastView 但**不自动消失** (致命错误必须用户确认)
//  - 顶部紧贴 toolbar 下方, 跟 ToastView 分开 overlay (两个可同时显示)
//  - 红色 destructive 样式 + retry 按钮 + dismiss X
//  - storageError 字符串进 Copy (i18n), retry/dismiss icon 用 SF Symbol
//

import SwiftUI

struct StorageErrorBanner: View {
    let message: String
    let onRetry: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.white)
                .font(Typography.body)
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
            // 重试按钮
            Button {
                onRetry()
            } label: {
                Label(Copy.storageRetry, systemImage: "arrow.clockwise")
                    .font(Typography.caption.weight(.medium))
                    .padding(.horizontal, Spacing.sm)
                    .frame(height: 28)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white.opacity(0.25))
            .foregroundStyle(.white)
            // 关闭按钮
            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(Typography.chromeCloseIcon)
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.toastCloseHelp)  // V6.37.5 已有 "关闭" key, 跟 ImmersivePhotoView close 语义一致
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(.red.opacity(0.95), in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(.white.opacity(0.15), lineWidth: 0.5)
        )
        .padding(.horizontal, Spacing.lg)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
