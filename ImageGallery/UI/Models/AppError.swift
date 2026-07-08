//
//  AppError.swift
//  ImageGallery
//
//  V6.161 (C21 错误处理统一): AppError protocol + GalleryError concrete 4 case
//   ARCHITECTURE v1.1.0 P1 项 C21 收口 — 1 个 protocol 收 6+ 个 onError / showToast(type: .error) /
//   storageErrorMessage 写入 / inline Text("失败") 等散乱 error 呈现路径
//
//  V6.405 (P1-1 拆分): AppError.swift 344 → 4 file (AppError + AppError+GalleryError +
//    AppError+Operations + AppError+Payloads)
//    拆分动机:
//      - 1 file 12 type (protocol + 2 enum + GalleryError 1 enum + 5 sub-enum + 2 struct + extension)
//      - 单 file 改 1 type 触发全 file 重编, IDE 跳转 / blame 不友好
//      - 跟 V6.95.1 UserDefaultsKeys / V6.402 StandardSortDescriptors 同范式: 1 file 1 关注点
//    拆分原则:
//      - AppError.swift (本 file): protocol + ErrorSeverity + ErrorRecovery + AppError default extension
//      - AppError+GalleryError.swift: GalleryError enum (12 case + 4 property)
//      - AppError+Operations.swift: 5 operation sub-enum (Folder/Tag/SmartFolder/PhotoMetadata/PhotoFolderMove)
//      - AppError+Payloads.swift: 2 payload struct (PhotoMetadataUpdateError/PhotoFolderMoveError)
//    行为零变化: 4 file 全在同一 module, type 互相引用 forward decl 兼容 Swift 编译
//    ImportLocationIssue 已在 Copy.swift 定义 (V6.163), 不在 AppError.swift 范围
//
//  设计动机 (R-18 K-1 audit 12 项 TODO P0):
//   现状 4 类散乱:
//     1. `model.showToast(msg, type: .error, duration: .long)` (transient) — ContentViewModel+Toast.swift:65
//     2. `model.storageErrorMessage = msg` (persistent banner) — ContentViewModel.swift:200
//     3. `onError: ((String) -> Void)?` 闭包 callback — MarkupService.swift:33
//     4. `onError: (Error) -> Void` 闭包 callback — RecycleBinService.swift:22 (含 GridViewModel+BatchRename)
//   + 反模式: `String(describing: err)` 丢 Error context (ContentViewModel.swift:359)
//
//  设计 (C21):
//   - 1 个 `AppError` protocol — 4 个必填 (userMessage / severity / recovery / technicalDetail)
//   - 1 个 `GalleryError` enum 4 case 收 6+ 散点 (markupSaveFailed / recycleBinFailed /
//     batchRenameFailed / storageUnavailable / importFailed / exportFailed)
//   - 1 个 `present(_:)` 入口在 ContentViewModel (本 file 不写, 见 ContentViewModel+Error.swift 新建) —
//     按 severity 自动选通道: .transient → toast / .persistent → banner / .fatal → .alert
//   - 0 view 改动 (banner / toast 仍消费原 channel, 写入方式收口)
//
//  V6.138 旧 onError: ((String) -> Void)? 兼容路径保留为 default nil, V6.161 不破坏现有 6+ caller
//  0 业务逻辑改动, 0 视觉/行为变化
//

import Foundation

// MARK: - V6.161: AppError protocol

/// V6.161 (C21): 统一 AppError 协议 — 所有用户可见 error 走这 1 个 protocol
///   4 必填字段:
///   - userMessage: 用户可见文案 (i18n via Copy.X) — 必填
///   - severity: 错误级别, 决定走哪个呈现通道 — 必填
///   - recovery: 恢复动作 (retry / undo / dismiss / contact support / nil) — 可选
///   - technicalDetail: 仅 Logger 记录 (含 Error.description + stack hint) — 可选
///
///   跟 V6.138 `onError: ((String) -> Void)?` 区别:
///     - V6.138: 1 个 String, 丢 Error 类型 + recovery 决策 + severity 路由
///     - V6.161: 1 个 AppError, 全信息保留, 1 个入口 present 路由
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

/// V6.161: 错误级别 — 决定 `present(_:)` 走哪条通道
enum ErrorSeverity: Equatable {
    /// 自动消失 (5s 长 toast) — 网络临时失败 / 通用 save 失败
    case transient
    /// 不自动消失 (顶部 banner) — storage 不可用 / 权限丢失
    case persistent
    /// 必须用户确认 (NSAlert) — data corruption / schema 不可恢复
    case fatal
}

/// V6.161: 恢复动作 — UI 渲染对应 button (重试 / 撤销 / 关闭 / 联系我们)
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

// MARK: - V6.161: AppError 协议 extension — 1 个 default implementation

extension AppError {
    /// V6.161: severity / recovery / technicalDetail 给 default, 子 enum 只覆盖 userMessage
    ///   跟 Swift protocol extension 范式一致, 跟 R-8 protocol extension 抽 method 同 pattern
    var severity: ErrorSeverity { .transient }
    var recovery: ErrorRecovery? { nil }
    var technicalDetail: String? { nil }
}
