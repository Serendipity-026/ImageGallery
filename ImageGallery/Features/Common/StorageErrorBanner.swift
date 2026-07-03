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
            // V6.96.12 (P1-C polish): 错误 icon 字号 Typography.body (13pt) → Typography.title3 (20pt)
            //   之前: 13pt icon + 28pt button — icon 视觉锤偏弱, 跟 retry button 字号差仅 1pt
            //   Photos 真版 destructive banner: 20-22pt icon 主导, 文字/button 次要
            //   改: 20pt regular (Font.title3) — icon 视觉锤"压住"整个 banner
            //   保持 .white + .fill 渲染 (icon 已经是 fill 模式, 不加 hierarchical)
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
            // V6.96.12 (P0-2 polish): retry button 样式 .borderedProminent + tint + foregroundStyle
            //   → 改 .bordered + 自定义 RoundedRectangle background
            //   之前: .borderedProminent + .tint(.white.opacity(0.25)) + .foregroundStyle(.white)
            //     3 个属性叠加在 macOS 上渲染不一致 — tint 是 fill 主导, foregroundStyle 是 label 文字色
            //     borderedProminent 内部用 tint 作 fill, white 文字有时被覆盖
            //   Photos 真版 retry: 透明背景 + 白字 + 1px white border (subtle destructive UI)
            //   改: .bordered + 0.18 opacity white background + RoundedRectangle 4pt
            //   视觉锤: 红色 banner 上"重试"按钮 — 透明胶囊 + 白色文字 + 微妙背景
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
            // 关闭按钮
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
            .help(Copy.toastCloseHelp)  // V6.37.5 已有 "关闭" key, 跟 ImmersivePhotoView close 语义一致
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
