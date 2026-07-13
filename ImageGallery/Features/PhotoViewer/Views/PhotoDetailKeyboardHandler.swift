//
//  PhotoDetailKeyboardHandler.swift
//  ImageGallery
//
//  Centralized keyboard handling for the large-photo viewer.
//
//  快捷键清单:
//   - ← / → : 上一张 / 下一张
//   - Z: fit ↔ actualSize 切换
//   - ⌘+: 放大 (走 SwiftUI .keyboardShortcut on Button, 不在此 handler — PhotoDetailToolbarView hiddenZoomInButton)
//   - ⌘-: 缩小
//   - ⌘0: 回到 fit
//   - I: 显示 / 隐藏 Inspector
//   - F: 收藏 / 取消收藏
//   - Delete: 删除或移到回收站
//   - Esc: 退出大图查看 (走 Button.keyboardShortcut, 不在此 handler)
//
//  键盘快捷键分工: ⌘+/⌘-/⌘0/Esc 走 SwiftUI Button .keyboardShortcut
//   - 此 handler 只接管 ←/→/Z/I/F/Delete (无法用 .keyboardShortcut 的运行时键, 或需要观察 viewModel 的)
//   - ⌘+/⌘-/⌘0/Esc 由 PhotoDetailToolbarView hidden Button 提供 .keyboardShortcut
//
//  实现机制 (SwiftUI macOS 14+):
//   - .focusable() 让 view 接收键盘焦点
//   - .onKeyPress(key, phases: .down) { ... return .handled }
//   - Color.clear.frame(0,0) 作为焦点宿主 (不可见, 不影响布局)
//

import SwiftUI

/// 集中所有大图查看页快捷键
/// Color.clear + .focusable + .onKeyPress 模式
struct PhotoDetailKeyboardHandler: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onPrev: () -> Void
    let onNext: () -> Void
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onFavorite: () -> Void
    let onToggleInspector: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.leftArrow) {
                onPrev()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                onNext()
                return .handled
            }
            // Space advances when the photo viewer owns keyboard focus.
            .onKeyPress(.space) {
                onNext()
                return .handled
            }
            .onKeyPress("z", phases: .down) { _ in
                viewModel.toggleZoomFitActualSize()
                return .handled
            }
            .onKeyPress("i", phases: .down) { _ in
                onToggleInspector()
                return .handled
            }
            .onKeyPress("f", phases: .down) { _ in
                onFavorite()
                return .handled
            }
            .onKeyPress(.delete) {
                onDelete()
                return .handled
            }
            .onKeyPress(.escape) {
                onDismiss()
                return .handled
            }
    }
}
