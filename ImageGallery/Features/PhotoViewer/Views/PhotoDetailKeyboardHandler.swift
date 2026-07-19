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
//   - Esc: 退出大图查看
//
//  键盘快捷键分工：菜单命令经 focused actions 路由，此 handler
//  仅接管需要查看器局部焦点的无修饰键。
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
    @FocusState private var isFocused: Bool
    @Bindable var viewModel: PhotoDetailViewModel
    let isTextInputActive: Bool
    let onPrev: () -> Void
    let onNext: () -> Void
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
                Task { @MainActor in
                    // The native toolbar is installed after the content view's
                    // first appearance and may briefly take first responder.
                    await Task.yield()
                    await Task.yield()
                    isFocused = true
                }
            }
            .onKeyPress(.leftArrow) {
                guard !isTextInputActive else { return .ignored }
                onPrev()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                guard !isTextInputActive else { return .ignored }
                onNext()
                return .handled
            }
            .onKeyPress(.space) {
                guard !isTextInputActive else { return .ignored }
                onNext()
                return .handled
            }
            .onKeyPress("z", phases: .down) { _ in
                guard !isTextInputActive else { return .ignored }
                viewModel.toggleZoomFitActualSize()
                return .handled
            }
            .onKeyPress("i", phases: .down) { _ in
                guard !isTextInputActive else { return .ignored }
                onToggleInspector()
                return .handled
            }
            .onKeyPress("f", phases: .down) { _ in
                guard !isTextInputActive else { return .ignored }
                onFavorite()
                return .handled
            }
            .onKeyPress(.delete) {
                guard !isTextInputActive else { return .ignored }
                onDelete()
                return .handled
            }
            .onKeyPress(.escape) {
                guard !isTextInputActive else { return .ignored }
                onDismiss()
                return .handled
            }
    }

}
