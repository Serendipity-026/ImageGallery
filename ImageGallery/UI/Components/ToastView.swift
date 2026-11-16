//
//  ToastView.swift
//  ImageGallery
//
//  轻量级提示条。底部弹出，自动消失。
//
//  支持:
//  - 加 .warning 类型 (橙色, 用于"复制 0 张图片"等需注意但非错误场景)
//  - 加 close button (用户主动 dismiss, 不等 duration)
//  - duration 仅控制自动消失时长；无可见倒计时进度条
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
            // System semantic colors follow Increase Contrast and appearance
            // settings; fixed .green/.red/.orange do not.
            case .success: return Color(nsColor: .systemGreen)
            case .error: return Color(nsColor: .systemRed)
            case .warning: return Color(nsColor: .systemOrange)
            // Unknown future values use the neutral accent tint.
            @unknown default: return .accentColor
            }
        }

        /// Errors need a small surface-level distinction in addition to a
        /// red symbol. On a visually dense photo canvas, color on the icon
        /// alone is too easy to miss; information and success remain quiet.
        var feedbackSurfaceTone: FeedbackSurfaceTone {
            switch self {
            case .error:
                return .critical
            case .info, .success, .warning:
                return .neutral
            @unknown default:
                return .critical
            }
        }
    }

    let message: String
    let type: ToastType
    /// 自动消失时长（秒）；由外层 task 计时，无可见进度条。
    let duration: TimeInterval
    /// close button 闭包: caller 负责从 toastQueue 移除当前 toast。
    let onDismiss: () -> Void
    /// undo action 闭包: nil 时不显示 [撤销] 按钮。
    ///   触发时: 调 undo + onDismiss (auto close toast)
    let undoAction: (() -> Void)?
    /// A non-destructive follow-up action for the completed operation.
    let action: ToastAction?

    private var isDismissible: Bool {
        OperationFeedbackPolicy.isDismissible(
            type: type,
            hasUndoAction: undoAction != nil,
            hasFollowUpAction: action != nil
        )
    }

    var body: some View {
        Group {
            if action != nil || undoAction != nil {
                ViewThatFits(in: .horizontal) {
                    compactContent
                        // A long result should choose the stacked treatment
                        // instead of squeezing the message into an
                        // unreadably narrow column beside two actions.
                        .fixedSize(horizontal: true, vertical: false)
                    stackedContent
                }
            } else {
                compactContent
            }
        }
        .padding(.horizontal, Spacing.lg)
        // Toast uses a compact vertical inset distinct from general spacing tokens.
        .padding(.vertical, 10)
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth, alignment: .leading)
        .feedbackSurface(tone: type.feedbackSurfaceTone)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(message)
        .accessibilityAddTraits((undoAction != nil || action != nil) ? .updatesFrequently : [])
        .onAppear {
            AccessibilityAnnouncement.post(
                message,
                priority: OperationFeedbackPolicy.announcementPriority(for: type)
            )
        }
        // Dismiss scheduling is owned by ContentViewModel.scheduleDismiss.
    }

    private var compactContent: some View {
        HStack(spacing: Spacing.sm) {
            // Hierarchical rendering gives SF Symbols layered tint while preserving the toast type color.
            Image(systemName: type.icon)
                .font(Typography.callout)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(type.tint)
            messageText
            actionControls
            dismissControl
        }
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Image(systemName: type.icon)
                    .font(Typography.callout)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(type.tint)
                messageText
                Spacer(minLength: 0)
                dismissControl
            }
            if action != nil || undoAction != nil {
                actionControls
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var messageText: some View {
        Text(message)
            .font(Typography.callout)
            .foregroundStyle(.primary)
            .lineLimit(2)
            // Feedback lives above content, so a long localized error must
            // wrap within the shared readable measure instead of widening
            // the floating surface beyond the current window.
            .fixedSize(horizontal: false, vertical: true)
            .layoutPriority(1)
    }

    private var actionControls: some View {
        HStack(spacing: Spacing.sm) {
            if let action {
                Button {
                    action.handler()
                    onDismiss()
                } label: {
                    Text(action.title)
                        .font(Typography.callout.weight(.semibold))
                }
                // A result's safe next step is an action, not a text link.
                // Use the same compact bordered treatment as the import and
                // storage-feedback surfaces so its hit target and hierarchy
                // remain clear on visually busy photo content.
                .buttonStyle(.bordered)
                .controlSize(.small)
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
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(Copy.toastUndoHelp)
                // Undo button exposes a stable action label because toast messages come from many workflows.
                .accessibilityIdentifier("toastUndoAction")
                .accessibilityLabel(Copy.a11yToastUndoButton)
                .accessibilityHint(Copy.a11yToastUndoButtonHint)
            }
        }
    }

    @ViewBuilder
    private var dismissControl: some View {
        if isDismissible {
            Button(action: onDismiss) {
                Image(systemName: IconNames.xmark)
                    .font(Typography.caption.weight(.semibold))
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(Copy.toastCloseHelp)
            .accessibilityIdentifier("toastDismiss")
            .accessibilityLabel(Copy.toastCloseHelp)
        }
    }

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
