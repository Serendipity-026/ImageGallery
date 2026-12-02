//
//  EmptyStateView.swift
//  ImageGallery
//
//  Shared empty-state component with optional CTA actions.
//

import SwiftUI

struct EmptyStateView: View {
    @State var appeared = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    /// Visual intent for deriving icon tint and backdrop fill.
    nonisolated enum Style: Equatable, Sendable {
        /// 引导类: 导入、查看 (蓝色圆形 + 蓝色 icon)
        case accent
        /// 预期空: 空文件夹/标签/回收站 (浅灰圆形 + 灰 icon)
        case neutral
        /// 警告: 临时性提示 (橙色圆形 + 橙色 icon)
        case warning
        /// 错误: 存储不可用等 (红色圆形 + 红色 icon)
        case destructive
    }

    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback, Swift 6 mode 不允许 closure 默认 Sendable
    /// Optional CTA action shown as a button.
    struct Action: @unchecked Sendable {
        let label: String
        var systemImage: String? = nil
        let onTap: () -> Void
    }

    let icon: String
    let title: String
    var subtitle: String? = nil
    /// Visual style used to derive colors.
    var style: Style = .accent
    /// 主操作（borderedProminent + 大尺寸）
    var primaryAction: Action? = nil
    /// 次要操作（bordered + 中尺寸）
    var secondaryAction: Action? = nil
    /// 是否使用原生 ContentUnavailableView 风格（macOS 15+）
    var useNativeStyle: Bool = false
    /// Uses the app icon in native style when available; falls back to the SF Symbol.
    var showAppIcon: Bool = false

    @ViewBuilder
    var body: some View {
        if useNativeStyle {
            nativeBody
        } else {
            customBody
        }
    }

    /// Optional keyboard shortcut for the primary CTA.
    var primaryActionShortcut: KeyboardShortcut? = nil

    // MARK: - Style Resolution

    var backdropFill: Color {
        switch style {
        case .accent:       return Color.accentColor.opacity(0.12)
        case .neutral:      return Surface.textPrimary.opacity(0.06)
        case .warning:      return Surface.warningOrange.opacity(0.12)
        case .destructive:  return Surface.destructive.opacity(0.12)
        @unknown default:    return Surface.textPrimary.opacity(0.06)
        }
    }

    var iconTint: Color {
        switch style {
        case .accent:       return .accentColor
        case .neutral:      return Surface.textSecondary
        case .warning:      return Surface.warningOrange
        case .destructive:  return Surface.destructive
        @unknown default:    return .secondary
        }
    }
}
