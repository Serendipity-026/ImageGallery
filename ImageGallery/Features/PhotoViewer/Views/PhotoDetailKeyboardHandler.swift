//
//  PhotoDetailKeyboardHandler.swift
//  ImageGallery
//
//  Centralized keyboard handling for the large-photo viewer.
//
//  快捷键清单:
//   - ← / → : 上一张 / 下一张
//   - Space: 下一张
//   - Z: fit ↔ actualSize 切换
//   - ⌘+: 放大（走 View menu Commands）
//   - ⌘-: 缩小
//   - I: 显示 / 隐藏 Inspector
//   - F: 收藏 / 取消收藏
//   - Delete: 删除或移到回收站
//   - Esc: 先关闭详情面板，再退出大图查看
//
//  键盘快捷键分工：菜单命令经 focused actions 路由，此 handler
//  仅接管需要查看器局部焦点的无修饰键。
//
//  实现机制 (SwiftUI macOS 14+):
//   - .focusable() 让 view 接收键盘焦点
//   - .onKeyPress(key, phases: .down) { ... return .handled }
//   - Color.clear.frame(0,0) 作为焦点宿主 (不可见, 不影响布局)
//

import AppKit
import SwiftUI

/// 集中所有大图查看页快捷键
/// Color.clear + .focusable + .onKeyPress 模式
struct PhotoDetailKeyboardHandler: View {
    @FocusState private var isFocused: Bool
    @State private var eventMonitor = ViewerKeyboardEventMonitor()
    let isTextInputActive: Bool
    let onPrev: () -> Void
    let onNext: () -> Void
    let onToggleZoom: () -> Void
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onFavorite: () -> Void
    let onToggleInspector: () -> Void

    var body: some View {
        Color.clear
            // A zero-sized focus host is not eligible to become AppKit's first
            // responder reliably. One point remains visually inert but focusable.
            .frame(width: 1, height: 1)
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onAppear {
                eventMonitor.start { event in
                    handleWindowKeyEvent(event)
                }
                Task { @MainActor in
                    // The native toolbar is installed after the content view's
                    // first appearance and may briefly take first responder.
                    await Task.yield()
                    await Task.yield()
                    isFocused = true
                }
            }
            .onDisappear {
                eventMonitor.stop()
            }
            .onKeyPress(.leftArrow) {
                guard canHandleViewerShortcut else { return .ignored }
                onPrev()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                guard canHandleViewerShortcut else { return .ignored }
                onNext()
                return .handled
            }
            .onKeyPress(.space) {
                guard canHandleViewerShortcut else { return .ignored }
                onNext()
                return .handled
            }
            .onKeyPress("z", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onToggleZoom()
                return .handled
            }
            .onKeyPress("i", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onToggleInspector()
                return .handled
            }
            .onKeyPress("f", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onFavorite()
                return .handled
            }
            .onKeyPress(.delete) {
                guard canHandleViewerShortcut else { return .ignored }
                onDelete()
                return .handled
            }
            .onKeyPress(.escape) {
                guard canHandleViewerShortcut else { return .ignored }
                onDismiss()
                return .handled
            }
    }

    private func handleWindowKeyEvent(_ event: NSEvent) -> NSEvent? {
        guard canHandleViewerShortcut,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
              !MainWindowKeyboardFocusPolicy.isTextInputResponder(event.window?.firstResponder)
        else {
            return event
        }

        switch event.keyCode {
        case 123:
            onPrev()
        case 124:
            onNext()
        case 49:
            onNext()
        case 51:
            onDelete()
        case 53:
            onDismiss()
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "z": onToggleZoom()
            case "i": onToggleInspector()
            case "f": onFavorite()
            default: return event
            }
        }
        return nil
    }

    private var canHandleViewerShortcut: Bool {
        !isTextInputActive && !MainWindowKeyboardFocusPolicy.isTextInputActive
    }
}

/// Delivers Viewer shortcuts even while a non-modal AppKit panel is key.
/// The monitor is installed only for the lifetime of the Viewer and passes
/// through all text-entry events untouched.
@MainActor
private final class ViewerKeyboardEventMonitor {
    private var monitor: Any?

    func start(handler: @escaping (NSEvent) -> NSEvent?) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: handler)
    }

    func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
    }

}
