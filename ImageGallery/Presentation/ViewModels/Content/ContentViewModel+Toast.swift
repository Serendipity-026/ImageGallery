//
//  ContentViewModel+Toast.swift
//  ImageGallery
//
//  Toast queue management.
//

import Foundation

extension ContentViewModel {
    /// Enqueues a toast and replaces any currently displayed toast.
    func enqueueToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil,
        action: ToastAction? = nil
    ) {
        let info = ToastInfo(
            message: message,
            type: type,
            duration: duration,
            undoAction: undoAction,
            action: action
        )
        if !toastQueue.isEmpty {
            toastQueue.removeFirst()
        }
        toastQueue.append(info)
        scheduleDismiss(after: info.duration.seconds)
    }

    /// Schedules automatic dismissal for the visible toast.
    func scheduleDismiss(after seconds: TimeInterval) {
        lifecycle.toastDismissTask?.cancel()
        lifecycle.toastDismissTask = Task { @MainActor [weak self] in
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

    /// Dismisses the visible toast after a user action.
    func scheduleDismissToast() {
        lifecycle.toastDismissTask?.cancel()
        lifecycle.toastDismissTask = nil
        guard !toastQueue.isEmpty else { return }
        toastQueue.removeFirst()
        if let next = toastQueue.first {
            scheduleDismiss(after: next.duration.seconds)
        }
    }

    /// 兼容旧 showToast 调用
    func showToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
    }
}
