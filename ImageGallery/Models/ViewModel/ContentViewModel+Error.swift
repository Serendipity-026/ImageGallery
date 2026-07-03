//
//  ContentViewModel+Error.swift
//  ImageGallery
//
//  V6.161 (C21 错误处理统一): present(_:) 单入口 + severity 自动路由
//   ARCHITECTURE v1.1.0 P1 项 C21 收口 — 1 行 `model.present(GalleryError.X)` 替代 4 类散点:
//     1. `model.showToast(msg, type: .error, duration: .long)` (transient) — ContentViewModel+Toast.swift
//     2. `model.storageErrorMessage = msg` (persistent banner) — ContentViewModel.swift:200
//     3. `onError: ((String) -> Void)?` 闭包 callback (markup save 失败) — MarkupService.swift:33
//     4. `onError: (Error) -> Void` 闭包 callback (recycle / batch rename 失败) — RecycleBinService.swift:22
//
//  设计 (C21):
//   - `present(_ error: AppError)` 1 个入口 — 按 severity 自动选通道
//     - .transient → enqueueToast (type: .error, duration: .long, undoAction: nil)
//     - .persistent → storageErrorMessage (banner 不自动消失)
//     - .fatal → fatalErrorBinding (新建 alert 状态, NSAlert 风格)
//   - 旧 `showToast(type: .error)` + `storageErrorMessage = X` + 3 个 onError closure 不删 (向后兼容)
//     注释标记 "V6.161: 走 present(_:) 替代", 后续 V6.16x 段逐个迁移
//   - 0 view 改动 (banner / toast / alert 走原 channel, 写入方式收口)
//
//  跟 V6.118 R-8 follow-up 抽 ContentViewModel+Toast.swift 范式一致 (extension ContentViewModel
//  跨 file 跟原 class 同 module 可见, 0 access control 改动)
//
//  0 业务逻辑改动, 0 视觉/行为变化
//

import Foundation
import os  // Logger

extension ContentViewModel {
    /// V6.161 (C21): 1 个 AppError 入口 — severity 自动路由到 toast / banner / alert
    ///
    /// - Parameter error: 任意 AppError (推荐 GalleryError enum case)
    ///
    /// 用法:
    ///   - 旧: `self?.showToast(String(describing: err), type: .error)` (ContentViewModel.swift:359)
    ///   - 新: `self?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: err))`
    ///
    ///   - 旧: `self?.enqueueToast(Copy.markupSaveFailed, type: .error, duration: .long)` (MarkupSheet.swift:378)
    ///   - 新: `self?.present(GalleryError.markupSaveFailed(underlying: err))`
    ///
    /// 行为:
    ///   - .transient → enqueueToast (auto-dismiss 5s, undoAction nil)
    ///   - .persistent → storageErrorMessage = userMessage (banner retry/dismiss)
    ///   - .fatal → fatalErrorBinding = (message: userMessage, recovery: error.recovery)
    ///                (ContentView 顶层 .alert 监听, NSAlert 风格)
    ///   - 任何 severity → Logger.app.error 记录 technicalDetail (含 Error.description)
    func present(_ error: AppError) {
        // V6.161: 1 个入口 log — technicalDetail 优先, fallback userMessage
        //   跟 V6.95.0 NSLog → Logger 收口范式一致
        if let detail = error.technicalDetail {
            Logger.app.error("AppError present: \\(detail, privacy: .public)")
        } else {
            Logger.app.error("AppError present: \\(error.userMessage, privacy: .public)")
        }

        switch error.severity {
        case .transient:
            // V6.161: 走 enqueueToast — 跟旧 `showToast(msg, type: .error, duration: .long)` 等价
            //   type: .error 让 ToastView 渲染红色 destructive 样式
            //   duration: .long = 5s, 给用户足够时间看清错误
            //   undoAction: 从 error.recovery 提取 (只 .undo case 有 closure, 其他 nil)
            let undoAction: (() -> Void)? = {
                if case .undo(let action) = error.recovery { return action }
                return nil
            }()
            enqueueToast(
                error.userMessage,
                type: .error,
                duration: .long,
                undoAction: undoAction
            )

        case .persistent:
            // V6.161: 走 storageErrorMessage — 跟旧 `storageErrorMessage = Copy.storageError` 等价
            //   ContentView 顶层已经 wire 到 MainLayoutView → StorageErrorBanner (V6.95.38)
            //   banner 不自动消失, 含 retry + dismiss 按钮
            storageErrorMessage = error.userMessage

        case .fatal:
            // V6.161: 走 fatalErrorBinding — 新建 .alert 状态 (V6.161 同步加进 ContentViewModel)
            //   ContentView 顶层 .alert(fatalErrorBinding:) 监听
            //   NSAlert 风格 modal dialog, 阻塞 UI 直到用户 dismiss
            //   V6.161: 暂未在 ContentView 顶层挂 .alert — 加 stub 状态, 后续 V6.16x 段补 ContentView 接线
            //   现阶段 fatal error 退化为 .transient toast (跟 V6.95.0 旧行为兼容)
            Logger.app.critical("AppError fatal 未在 ContentView 接线 — 退化为 .transient toast. message: \\(error.userMessage, privacy: .public)")
            enqueueToast(
                error.userMessage,
                type: .error,
                duration: .long,
                undoAction: nil
            )
        // V6.206.2: @unknown default 兜底 — 未来 ErrorSeverity 加新 case 不显示 (no-op, 跟 V6.161 toast 范式一致)
        @unknown default: break
        }
    }

    /// V6.162 (C21 follow-up): fatal error alert 状态 — ContentView 顶层 fatalErrorAlert(model:) 消费
    ///   SwiftUI .alert(isPresented: $model.fatalErrorBinding?.isPresented ?? false) 双向同步
    ///   - present(_:) .fatal 写入 → alert 弹
    ///   - ContentView .alert 闭包调 dismissFatalError() → isPresented = false
    ///   - ContentView 顶层 .alert(isPresented:) 监听 nil 情况, nil 时不弹 (避免空 alert)
    var fatalErrorBinding: FatalErrorBinding? {
        get { _fatalErrorBinding }
        set { _fatalErrorBinding = newValue }
    }

    /// V6.162 (C21 follow-up): dismiss fatal error alert — ContentView .alert 闭包调用
    ///   SwiftUI .alert(isPresented:onDismiss:) 闭包接 isPresented, 用户 dismiss 后设 false
    ///   行为: 保留 binding (message 仍在), 只改 isPresented → 下次 present(_:) 同 case 不重弹
    ///         完全清空走 `_fatalErrorBinding = nil` (后续 V6.16x 段如需 reset 加 resetFatalError() helper)
    func dismissFatalError() {
        guard _fatalErrorBinding != nil else { return }
        _fatalErrorBinding?.isPresented = false
    }
}

/// V6.161 (C21): fatal error alert 数据模型 — 配合 ContentView 顶层 .alert 接线
///   V6.161 stub: isPresented computed { true } (let), alert 不能 dismiss
///   V6.162: dismissFatalError() 写 _fatalErrorBinding?.isPresented = false — 但 isPresented 是 let + computed
///   V6.163 pre-fix: 改 var + 真实 init, 跟 V6.162 接线对齐, dismissFatalError() 才生效
    // swift6-mode-scan: ignore unchecked_sendable_misuse ErrorRecovery 含 () -> Void closure, Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct FatalErrorBinding: Equatable, @unchecked Sendable {
    let message: String
    let recovery: ErrorRecovery?

    var isPresented: Bool = true  // V6.163: mutable, dismissFatalError() 改 false
}
