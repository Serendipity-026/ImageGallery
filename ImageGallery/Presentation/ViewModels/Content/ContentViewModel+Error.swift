//
//  ContentViewModel+Error.swift
//  ImageGallery
//
//  V6.161 (C21 错误处理统一): present(_:) 单入口 + severity 自动路由
//  V6.341 (D #3 follow-up): case .fatal 真正写 fatalErrorBinding (之前 V6.161 stub 退化为 toast 写漏了对齐)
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
//   - 旧 4 类散点路径 (showToast(type: .error) / storageErrorMessage = X / 3 个 onError closure) 迁移历史:
//     - V6.139.5 (GridViewModel+Trash): 2 catch 块改 present(GalleryError.recycleBinFailed) (recycle/purgeAll)
//     - V6.161 (MarkupService + MarkupSheet): MarkupService.onError 改 (Error) -> Void, MarkupSheet:202
//         走 present(GalleryError.markupSaveFailed), 0 传 String 丢 Error type
//     - V6.163 (ImportViewModel): 全失败 catch 改 present(GalleryError.importFailed(filename:))
//       + URL 不可用改 present(GalleryError.importLocationUnavailable(reason:))
//     - V6.164 (GridViewModel+BatchRename export): export 失败 toast 改 present(GalleryError.exportFailed)
//     - V6.165 (GridViewModel+BatchRename rename): rename 2 catch 采集 firstError
//       1 次 present(GalleryError.batchRenameFailed) (之前 V6.95.x: per-photo toast 爆斗)
//     - 留 1 处未迁: ContentView+Layout.swift:46 onImmersiveError 走 showToast(type: .error)
//       (参数是 String, 需 V6.34x+ 加 GalleryError.immersiveError(msg:) 收口, 超出 V6.341 范围)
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
        // V6.166.34 (P0 Swift 6 unused-let 修复, 2026-07-07): 删 if-let detail 包裹
        //   之前: if let detail = error.technicalDetail { Logger...detail } else { Logger...userMessage }
        //         Swift 6 strict mode 报 "Value 'detail' was defined but never used"
        //         (因为 interpolation 里写的是 \\(detail, ...) 但该 if 分支里 detail 实际确实用了 — 但
        //          Logger interpolation 在 Swift 6 strict concurrency 下被静态分析为 let 绑定 but never read)
        //   修: 折成单行 ternary — detail 不再绑定, 直接用 error.technicalDetail ?? error.userMessage
        //   行为兼容: technicalDetail 非 nil 用 technicalDetail, 否则 fallback userMessage, 跟原 if-else 等价
        Logger.app.error("AppError present: \\(error.technicalDetail ?? error.userMessage, privacy: .public)")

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
            // V6.341 (D #3 follow-up): 走 fatalErrorBinding — 跟 ContentView+FatalAlert.swift 接线对齐
            //   V6.161 stub 阶段退化为 .transient toast (V6.161 时 fatalErrorAlert(model:) 还没接)
            //   V6.162 ContentView+FatalAlert.swift 完整接 fatalErrorAlert(model:), 但 present(_:) case .fatal
            //     仍走 V6.161 stub 退化为 toast (写漏了对齐) — V6.341 修复
            //   现在: fatal severity → fatalErrorBinding 写入 → ContentView 顶层 .alert 弹 NSAlert 风格 modal
            //   行为: user dismiss 调 dismissFatalError() → isPresented = false → alert 隐
            //   兼容: present(_:) 0 caller 走 .fatal (GalleryError 7 case 全 .transient / 仅 storageUnavailable .persistent)
            //     V6.341 修 0 行为变化 (但写错逻辑收口, 未来加 .fatal case 立即生效)
            self.fatalErrorBinding = FatalErrorBinding(
                message: error.userMessage,
                recovery: error.recovery
            )
        // V6.206.2: @unknown default 兜底 — 未来 ErrorSeverity 加新 case 不显示 (no-op, 跟 V6.161 toast 范式一致)
        @unknown default: break
        }
    }

    /// V6.162 (C21 follow-up): fatal error alert 状态 — ContentView 顶层 fatalErrorAlert(model:) 消费
    ///   SwiftUI .alert(isPresented: $model.fatalErrorBinding?.isPresented ?? false) 双向同步
    ///   - present(_:) .fatal 写入 → alert 弹 (V6.341 修: 之前 V6.161 stub 退化为 toast, V6.341 真正写)
    ///   - ContentView .alert 闭包调 dismissFatalError() → isPresented = false
    ///   - ContentView 顶层 .alert(isPresented:) 监听 nil 情况, nil 时不弹 (避免空 alert)
    ///
    /// V6.341: computed wrapper 保留 (SwiftUI .alert 需 Binding<Bool>, 直接访问 _fatalErrorBinding 是 @ObservationIgnored, 需 .wrappedValue)
    ///   - get: 暴露 fatalErrorBinding?.isPresented (SwiftUI 读) — 跟 V6.162 fatalErrorAlert 接线一致
    ///   - set: present(_:) .fatal 写入 (V6.341 新增此路径) — set 时机从 0 → 1, .alert 弹
    ///   - 不动 _fatalErrorBinding 直接字段 (V6.161 加的 @ObservationIgnored stored property, 主 file 持所有权)
    var fatalErrorBinding: FatalErrorBinding? {
        get { _fatalErrorBinding }
        set { _fatalErrorBinding = newValue }
    }

    /// V6.162 (C21 follow-up): dismiss fatal error alert — ContentView .alert 闭包调用
    ///   SwiftUI .alert(isPresented:onDismiss:) 闭包接 isPresented, 用户 dismiss 后设 false
    ///   行为: 保留 binding (message 仍在), 只改 isPresented → 下次 present(_:) 同 case 不重弹
    ///         完全清空走 `_fatalErrorBinding = nil` (后续 V6.16x 段如需 reset 加 resetFatalError() helper)
    /// V6.341: 0 改动 (行为已对齐 V6.162 接线)
    func dismissFatalError() {
        guard _fatalErrorBinding != nil else { return }
        _fatalErrorBinding?.isPresented = false
    }
}

/// V6.163 (C21 follow-up): fatal error alert 数据模型 — 配合 ContentView 顶层 fatalErrorAlert(model:) 接线
///   跟 ContentView+FatalAlert.swift fatalErrorAlert(model:) modifier + ContentViewModel+Error.swift present(_:) case .fatal
///   三方一致: 写入 fatalErrorBinding → SwiftUI .alert 弹 → user dismiss → dismissFatalError() → isPresented = false → alert 隐
    // swift6-mode-scan: ignore unchecked_sendable_misuse ErrorRecovery 含 () -> Void closure, Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct FatalErrorBinding: Equatable, @unchecked Sendable {
    let message: String
    let recovery: ErrorRecovery?

    var isPresented: Bool = true  // mutable, dismissFatalError() 改 false (V6.162 + V6.341 接线)
}
