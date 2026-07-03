//
//  ContentView+FatalAlert.swift
//  ImageGallery
//
//  V6.123.3: 抽 fatal error alert modifier 到独立 file
//    - fatalErrorAlert(model:): V6.161 stub (isPresented 永远 true) + V6.162 mutable dismiss
//    跟 V6.123.1/2 (+LifecycleHooks/+ContentBody) 同范式 — 跨 file extension
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file + extension):
//    - ContentViewModel.fatalErrorBinding / dismissFatalError() (ContentViewModel+Error.swift)
//    - FatalErrorBinding.recovery: .retry/.undo/.dismiss/.contactSupport
//    - Binding<Bool> (SwiftUI 5.10+)
//    - Copy.fatalErrorTitle / .storageRetry / .undo / .ok / .fatalContactSupportHint (i18n)
//

import Foundation
import SwiftUI

// MARK: - V6.162 (C21 follow-up): fatal error alert modifier
//
// ContentView 顶层 fatal alert 接线 — present(_:) .fatal severity 写入
// model.fatalErrorBinding, 此 modifier 监听 .isPresented 弹 NSAlert 风格 modal
// 跟 V6.19.0 shareSheet / V4.10.0 batchActionDialogs / V6.95.0 smartFolderCreateSheet 范式一致
//   (extension View + @MainActor + @ViewBuilder, 1 个 model 注入参数)
//
// V6.161 stub: FatalErrorBinding.isPresented 永远 true, alert 不能 dismiss
// V6.162: isPresented mutable, dismissFatalError() 由 .alert onDismiss 闭包调用
extension View {
    @MainActor
    func fatalErrorAlert(model: ContentViewModel) -> some View {
        // V6.162: SwiftUI .alert 不接 Optional<FatalErrorBinding> — 用 binding 抽 isPresented
        //   isPresented = false (binding 默认值) 时 alert 隐
        //   model.fatalErrorBinding 写入 → binding 立即 .wrappedValue = true → alert 弹
        //   用户 dismiss (点 OK / 按 ESC) → onDismiss 闭包调 model.dismissFatalError()
        let isPresented = Binding<Bool>(
            get: { model.fatalErrorBinding?.isPresented ?? false },
            set: { newValue in
                if !newValue {
                    model.dismissFatalError()
                }
            }
        )
        return self.alert(
            Copy.fatalErrorTitle,
            isPresented: isPresented,
            presenting: model.fatalErrorBinding
        ) { binding in
            // V6.162: button 数量根据 recovery 类型动态生成
            //   .retry → 加 "重试" button 调 closure + dismiss
            //   .undo → 加 "撤销" button 调 closure + dismiss
            //   .dismiss / .contactSupport / nil → 仅 "好" button
            switch binding.recovery {
            case .retry(let action):
                Button(Copy.storageRetry) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .undo(let action):
                Button(Copy.undo) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .dismiss, .contactSupport, .none:
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            // V6.206.2: @unknown default 兜底 — 未来 ErrorRecovery 加新 case 走 .dismiss 范式 (仅 OK button)
            @unknown default:
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            }
        } message: { binding in
            // V6.162: alert 主体文案走 FatalErrorBinding.message
            //   contactSupport 额外显示 support 提示
            if case .contactSupport = binding.recovery {
                Text("\(binding.message)\n\n\(Copy.fatalContactSupportHint)")
            } else {
                Text(binding.message)
            }
        }
    }
}
