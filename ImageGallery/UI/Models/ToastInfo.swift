//
//  ToastInfo.swift
//  ImageGallery
//
//  Toast 通知的数据模型。
//  自定义 == 忽略 id（UUID 每次 init 变）和 undoAction（闭包不可比），
//  保持 message/type/duration 比对语义。
//

import Foundation

/// UI queue state. It deliberately is not `Sendable` because `undoAction`
/// captures presentation-layer work that must remain on the main actor.
struct ToastInfo: Equatable, Identifiable {
    /// Toast 显示时长
    nonisolated enum Duration: Equatable {
        case short   // 2s
        case normal  // 2.5s（默认值）
        case long    // 5s（错误 toast 用 .long 让用户看清）

        var seconds: TimeInterval {
            switch self {
            case .short: return 2
            case .normal: return 2.5
            case .long: return 5
            // Unknown future values fall back to the default duration.
            @unknown default: return 2.5
            }
        }
    }

    let id: UUID
    let message: String
    let type: ToastView.ToastType
    let duration: Duration
    /// 撤销动作闭包，用于破坏性操作后的 toast 撤销入口。
    ///   nil = 普通 toast (无撤销入口)
    let undoAction: (() -> Void)?

    init(
        message: String,
        type: ToastView.ToastType,
        duration: Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        self.id = UUID()
        self.message = message
        self.type = type
        self.duration = duration
        self.undoAction = undoAction
    }

    /// 自定义 Equatable：忽略 id（UUID 每次 init 不同）+ undoAction（闭包不可比）
    ///   message/type/duration 才是业务语义
    static func == (lhs: ToastInfo, rhs: ToastInfo) -> Bool {
        lhs.message == rhs.message
            && lhs.type == rhs.type
            && lhs.duration == rhs.duration
    }
}
