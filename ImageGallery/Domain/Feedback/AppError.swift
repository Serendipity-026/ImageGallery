//
//  AppError.swift
//  ImageGallery
//
//  Shared error protocol and presentation metadata.
//
//  AppError centralizes user-facing errors so callers can route every failure
//  through ContentViewModel.present(_:), while each error still carries:
//    - localized user copy
//    - presentation severity
//    - optional recovery action
//    - optional technical detail for logs
//

import Foundation

// MARK: - AppError protocol

/// A typed user-facing error that can be routed to toast, banner, or alert UI.
protocol AppError: Error {
    /// 用户可见文案 (i18n via Copy.X)
    var userMessage: String { get }

    /// 错误级别 — 决定走哪个呈现通道
    var severity: ErrorSeverity { get }

    /// 恢复动作 — nil = 用户只能 dismiss
    var recovery: ErrorRecovery? { get }

    /// 仅 Logger 记录 — 含 Error.description + 上下文 (e.g. "Photo(filename:IMG_001.jpg) markupData save 失败")
    ///   不进 UI, 不进 Copy i18n
    var technicalDetail: String? { get }
}

/// Presentation severity used by `ContentViewModel.present(_:)`.
nonisolated enum ErrorSeverity: Equatable {
    /// 自动消失 (5s 长 toast) — 网络临时失败 / 通用 save 失败
    case transient
    /// 不自动消失 (顶部 banner) — storage 不可用 / 权限丢失
    case persistent
    /// 必须用户确认 (NSAlert) — data corruption / schema 不可恢复
    case fatal
}

/// Optional recovery action surfaced by error UI.
enum ErrorRecovery: Equatable {
    case retry(() -> Void)
    case undo(() -> Void)
    case dismiss(() -> Void)
    case contactSupport

    /// Equatable 简化 (closure 不参与比较) — 仅判别 case 类型
    ///   SwiftUI `.animation(value:)` 用得上
    static func == (lhs: ErrorRecovery, rhs: ErrorRecovery) -> Bool {
        switch (lhs, rhs) {
        case (.retry, .retry), (.undo, .undo), (.dismiss, .dismiss), (.contactSupport, .contactSupport):
            return true
        default:
            return false
        }
    }
}

// MARK: - Defaults

extension AppError {
    /// Most app errors are transient toast messages without recovery actions.
    var severity: ErrorSeverity { .transient }
    var recovery: ErrorRecovery? { nil }
    var technicalDetail: String? { nil }
}
