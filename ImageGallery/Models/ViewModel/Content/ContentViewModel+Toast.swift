//
//  ContentViewModel+Toast.swift
//  ImageGallery
//
//  V6.118 (R-8 follow-up): 从 ContentViewModel.swift 抽 Toast 业务 4 func 到独立 file
//   抽完后 ContentViewModel.swift 523 → ~395 行
//   跟 V6.28.1 GridViewModel+BatchOps / +BatchRename / +Operations 同 pattern:
//   extension 跟主 @MainActor @Observable class 同 module 可见, 0 改 access control
//   0 业务逻辑改动, 0 测试改动
//

import Foundation

extension ContentViewModel {
    /// V5.13: Toast 队列
    /// V6.29.1: 加 undoAction 参数 — 破坏性操作可撤回 (Photos.app 范式)
    ///   undoAction 同时 push 到 ImageGalleryUndoManager (⌘Z 也能撤销同一操作)
    func enqueueToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        let info = ToastInfo(message: message, type: type, duration: duration, undoAction: undoAction)
        // V6.95.37 (comprehensive audit K.1.1): 总是替换队首 + 重新 schedule
        //   之前: if count == 1 schedule (count==2 不 schedule, 新 toast 排队等旧 dismiss)
        //   用户感知: 第 2/N 个 toast 入队后不立即显示, 旧 toast 剩余 duration 才轮到
        //   修复: 总是 removeFirst 替换队首 + append 新 toast + scheduleDismiss
        //   - 新 toast 立即显示 (queue.first 立即是 info)
        //   - 旧 toast 被替换 (Photos 真版行为, 跟系统 Notification 一致)
        //   - scheduleDismiss 内部 toastTask?.cancel() 覆盖旧 task
        if !toastQueue.isEmpty {
            toastQueue.removeFirst()
        }
        toastQueue.append(info)
        scheduleDismiss(after: info.duration.seconds)
    }

    /// V5.13: dismiss task 单点维护
    func scheduleDismiss(after seconds: TimeInterval) {
        toastTask?.cancel()
        // V6.185.2 (P1 polish): 加 [weak self] 防 retain cycle — toastTask 存到 var,
        //   强 capture self → self.toastTask 持有 task, task 闭包持有 self → cycle
        //   跟 V6.10/V6.11 修 importPhotos 范式一致
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds) * TimeConstants.nanosecondsPerSecond)
            guard !Task.isCancelled else { return }
            guard let self else { return }
            guard !self.toastQueue.isEmpty else { return }
            self.toastQueue.removeFirst()
            if let next = self.toastQueue.first {
                self.scheduleDismiss(after: next.duration.seconds)
            }
        }
    }

    /// V6.21.1 (Phase 1.2 UX polish): 用户主动 dismiss toast (close button)
    func scheduleDismissToast() {
        toastTask?.cancel()
        toastTask = nil
        guard !toastQueue.isEmpty else { return }
        toastQueue.removeFirst()
        if let next = toastQueue.first {
            scheduleDismiss(after: next.duration.seconds)
        }
    }

    /// 兼容旧 showToast 调用
    /// V6.29.1: 支持 undoAction (透传给 enqueueToast)
    func showToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
    }
}
