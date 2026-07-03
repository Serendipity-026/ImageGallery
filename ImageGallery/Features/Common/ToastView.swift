//
//  ToastView.swift
//  ImageGallery
//
//  V6.126 (R-13 a11y P2 P2-12): undo button 加 .accessibilityLabel / Hint
//    之前: undo button 走 .contain 内部朗读 Text(Copy.undo) = "撤销"
//    现在: button 自身加 label = Copy.a11yToastUndoButton ("撤销操作")
//        + hint = Copy.a11yToastUndoButtonHint ("点按触发撤销, 之后 toast 自动消失")
//    V6.121 原计划"听到撤销 删除" — 不可行, toast message 来自 caller 各种场景
//    走通用"撤销操作" + 详细 hint, 跟 V6.123 P0-b DetailView 模式一致
//    2 个新 Copy key (a11yToastUndoButton / a11yToastUndoButtonHint)
//    0 业务逻辑改动
//
//  轻量级提示条。底部弹出，自动消失。
//
//  V6.21.1 (Phase 1.2 UX polish):
//  - 加 .warning 类型 (橙色, 用于"复制 0 张图片"等需注意但非错误场景)
//  - 加 close button (用户主动 dismiss, 不等 duration)
//  - 加底部 progress indicator (duration 内 100% → 0%, 让用户知道 toast 几时消失)
//  - 顶部 padding 从 80pt → 8pt (紧贴 status bar 上方, Photos 范式)
//
//  V6.29.1 (IA — Undo ⌘Z toast):
//  - 加 undoAction 闭包支持 — 破坏性操作后 toast 显示 [撤销] 按钮 (Photos.app 范式)
//  - 点 [撤销] 触发 undo + auto-dismiss toast
//  - 跟 ImageGalleryUndoManager.registerUndoOnly() 联动 (⌘Z 也能撤销同一操作)
//

import SwiftUI
import AppKit  // V6.64.1 (A11y): NSAccessibility.post announcement — VoiceOver 朗读 toast

struct ToastView: View {
    enum ToastType {
        case info
        case success
        case error
        case warning   // V6.21.1: 橙色 (例: "复制 0 张图片" / "导出文件已存在")

        var icon: String {
            switch self {
            case .info: return "info.circle.fill"
            case .success: return "checkmark.circle.fill"
            case .error: return IconNames.exclamationmarkTriangleFill
            case .warning: return "exclamationmark.circle.fill"
            // V6.183.1: @unknown default 兜底 (V6.178 范式)
            @unknown default: return IconNames.exclamationmarkTriangleFill
            }
        }

        var tint: Color {
            switch self {
            case .info: return .accentColor
            case .success: return .green
            case .error: return .red
            case .warning: return .orange
            // V6.183.1: @unknown default 兜底 (V6.178 范式)
            @unknown default: return .accentColor
            }
        }
    }

    let message: String
    let type: ToastType
    /// V6.21.4: duration 参数 — progress bar countdown 用 (之前 V6.21.1 hardcode 1 不动)
    let duration: TimeInterval
    /// V6.21.1: close button 闭包 — caller (MainLayoutView) 调 enqueueToast 的反向操作, 把 toastQueue.removeFirst()
    let onDismiss: () -> Void
    /// V6.29.1: undo action 闭包 — nil 时不显示 [撤销] 按钮
    ///   触发时: 调 undo + onDismiss (auto close toast)
    let undoAction: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    // V6.21.4 (audit fix #1): @State progress — duration 内 1.0 → 0.0 真动画
    //   之前 V6.21.1 ProgressView(value: 1) hardcode static, bar 永远 100% 不动

    var body: some View {
        HStack(spacing: Spacing.sm) {
            // V6.96.12 (P0-1 polish): icon 加 .symbolRenderingMode(.hierarchical)
            //   之前: 纯 .foregroundStyle(type.tint) flat fill — 失去 SF Symbol 多层视觉锤
            //   Photos 真版 + EmptyStateView.backdropIcon 都用 hierarchical 渲染
            //   统一: hierarchical 自动派生 tint 的 100% / 50% / 25% 三层, 给 toast 视觉锤
            //   type.tint (accent / green / red / orange) 走 primary layer, secondary 派生自动
            //   视觉对比: flat fill (单调) → hierarchical (SF Symbol 标准多层, 视觉更精致)
            Image(systemName: type.icon)
                .font(Typography.callout)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(type.tint)
            Text(message)
                .font(Typography.callout)
                .foregroundStyle(.primary)
                .lineLimit(2)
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
                // V6.126 (R-13 a11y P2 P2-12): undo button 加 .accessibilityLabel / Hint
                //   之前: undo button 走 .contain 内部朗读 Text(Copy.undo) = "撤销" (无动作语境)
                //   现在: button 自身加 label = "撤销操作" + hint = "点按触发撤销..."
                //   VoiceOver 跳读 button 时能听到完整动作描述, 跟 V6.123 P0-b DetailView 模式一致
                //   V6.121 原计划"听到撤销 删除", 但 toast message 来自 caller 各种场景
                //   (删除 / 收藏 / 标签 / 排序), 没法静态拼"撤销 删除" — 走通用"撤销操作"
                .accessibilityLabel(Copy.a11yToastUndoButton)
                .accessibilityHint(Copy.a11yToastUndoButtonHint)
            }
        }
        .padding(.horizontal, Spacing.lg)
// V6.229 audit mark: padding 10 字面量保留 — Toast 10pt vertical 跟其他 padding 体系不一致, Photos 范式保留
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.popover))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.popover)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: BorderWidth.hairline)
        )
        // V6.95.25 (V-6 P2 T12): dark mode shadow 调 sutil
        //   opacity 0.55 → 0.40 (Photos 真版 dark mode toast 0.30-0.40)
        //   radius 14 → 12 (跟 opacity 减少同步, shadow 范围收紧)
        //   y 4 → 3 (shadow 偏移更紧, 视觉'贴面' 感更强)
        //   light mode 完全不动 (0.15/8/3 已 OK)
        // V6.95.31 (polish P1-3 残部): 走 Elevation.toast(for: colorScheme) token
        //   跟 Surface.selected(for: ColorScheme) / ratingUnfilled(for:) 同款双值族模式
        //   0.15/8/3 light + 0.40/12/3 dark, y 一致 (3) — 原 y: 3 : 3 冗余清理
        .shadow(
            color: Elevation.toast(for: colorScheme).color,
            radius: Elevation.toast(for: colorScheme).radius,
            y: Elevation.toast(for: colorScheme).y
        )
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(message)
        .accessibilityAddTraits(undoAction != nil ? .updatesFrequently : [])
        .onAppear {
            NSAccessibility.post(
                element: NSApp.mainWindow as Any,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: message,
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ]
            )
        }
        // V6.95.0: 删 .task 死代码 — sleep 后没调 onDismiss
        //   实际 dismiss 由 ContentViewModel.scheduleDismiss(通过 toastTask) 统一驱动
        //   这里 sleep 不做事 — 伙众以为 toast 自身会 dismiss, 实际不是
        //   削除后读者不再回头来看这圖幕分析 dismiss 机制
    }  // closes var body

}
#Preview {
    VStack(spacing: Spacing.md) {
        ToastView(message: "已导入 12 张图片", type: .success, duration: 2.5, onDismiss: {}, undoAction: nil)
        // V6.29.1 preview: undo toast
        ToastView(message: "已移到回收站 5 张", type: .info, duration: 5, onDismiss: {}, undoAction: { _ = "undo" })  // V6.95.51: 改 _ = "undo" — #Preview 块 print 调试无意义
        ToastView(message: "复制失败：磁盘空间不足", type: .error, duration: 5.0, onDismiss: {}, undoAction: nil)
        ToastView(message: "已切换到「旅行」文件夹", type: .info, duration: 2.5, onDismiss: {}, undoAction: nil)
        ToastView(message: "复制 0 张图片 — selection 为空", type: .warning, duration: 2.5, onDismiss: {}, undoAction: nil)
    }
    .padding()
    .frame(width: 400)
}
