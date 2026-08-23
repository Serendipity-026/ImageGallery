//
//  ToastView.swift
//  ImageGallery
//
//  轻量级提示条。底部弹出，自动消失。
//
//  支持:
//  - 加 .warning 类型 (橙色, 用于"复制 0 张图片"等需注意但非错误场景)
//  - 加 close button (用户主动 dismiss, 不等 duration)
//  - 加底部 progress indicator (duration 内 100% → 0%, 让用户知道 toast 几时消失)
//  - 加 undoAction 闭包支持 — 破坏性操作后 toast 显示 [撤销] 按钮
//  - 点 [撤销] 触发 undo + auto-dismiss toast
//  - 跟 ImageGalleryUndoManager.registerUndoOnly() 联动 (⌘Z 也能撤销同一操作)
//

import SwiftUI
import AppKit

struct ToastView: View {
    enum ToastType {
        case info
        case success
        case error
        case warning   // 橙色 (例: "复制 0 张图片" / "导出文件已存在")

        var icon: String {
            switch self {
            case .info: return "info.circle.fill"
            case .success: return "checkmark.circle.fill"
            case .error: return IconNames.exclamationmarkTriangleFill
            case .warning: return "exclamationmark.circle.fill"
            // Unknown future values fall back to the most visible icon.
            @unknown default: return IconNames.exclamationmarkTriangleFill
            }
        }

        var tint: Color {
            switch self {
            case .info: return .accentColor
            case .success: return .green
            case .error: return .red
            case .warning: return .orange
            // Unknown future values use the neutral accent tint.
            @unknown default: return .accentColor
            }
        }
    }

    let message: String
    let type: ToastType
    /// duration 参数: progress bar countdown 用。
    let duration: TimeInterval
    /// close button 闭包: caller 负责从 toastQueue 移除当前 toast。
    let onDismiss: () -> Void
    /// undo action 闭包: nil 时不显示 [撤销] 按钮。
    ///   触发时: 调 undo + onDismiss (auto close toast)
    let undoAction: (() -> Void)?
    /// A non-destructive follow-up action for the completed operation.
    let action: ToastAction?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: Spacing.sm) {
            // Hierarchical rendering gives SF Symbols layered tint while preserving the toast type color.
            Image(systemName: type.icon)
                .font(Typography.callout)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(type.tint)
            Text(message)
                .font(Typography.callout)
                .foregroundStyle(.primary)
                .lineLimit(2)
            if let action {
                Button {
                    action.handler()
                    onDismiss()
                } label: {
                    Text(action.title)
                        .font(Typography.callout.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .accessibilityIdentifier(action.accessibilityIdentifier)
            }
            if let undoAction {
                Button {
                    undoAction()
                    onDismiss()
                } label: {
                    Text(Copy.undo)
                        .font(Typography.callout.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .help(Copy.toastUndoHelp)
                // Undo button exposes a stable action label because toast messages come from many workflows.
                .accessibilityIdentifier("toastUndoAction")
                .accessibilityLabel(Copy.a11yToastUndoButton)
                .accessibilityHint(Copy.a11yToastUndoButtonHint)
            }
        }
        .padding(.horizontal, Spacing.lg)
        // Toast uses a compact vertical inset distinct from general spacing tokens.
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: BorderWidth.hairline)
        )
        // Elevation token carries the light/dark shadow values.
        .shadow(
            color: Elevation.toast(for: colorScheme).color,
            radius: Elevation.toast(for: colorScheme).radius,
            y: Elevation.toast(for: colorScheme).y
        )
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(message)
        .accessibilityAddTraits((undoAction != nil || action != nil) ? .updatesFrequently : [])
        .onAppear {
            AccessibilityAnnouncement.post(message, priority: .high)
        }
        // Dismiss scheduling is owned by ContentViewModel.scheduleDismiss.
    }  // closes var body

}
#Preview {
    VStack(spacing: Spacing.md) {
        ToastView(message: "已导入 12 张图片", type: .success, duration: 2.5, onDismiss: {}, undoAction: nil, action: nil)
        ToastView(message: "已移到回收站 5 张", type: .info, duration: 5, onDismiss: {}, undoAction: { _ = "undo" }, action: nil)
        ToastView(message: "复制失败：磁盘空间不足", type: .error, duration: 5.0, onDismiss: {}, undoAction: nil, action: nil)
        ToastView(message: "已切换到「旅行」文件夹", type: .info, duration: 2.5, onDismiss: {}, undoAction: nil, action: nil)
        ToastView(message: "复制 0 张图片 — selection 为空", type: .warning, duration: 2.5, onDismiss: {}, undoAction: nil, action: nil)
    }
    .padding()
    .frame(width: 400)
}
