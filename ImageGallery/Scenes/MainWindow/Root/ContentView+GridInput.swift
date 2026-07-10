//
//  ContentView+GridInput.swift
//  ImageGallery
//
//  V5.51-4: 从 ContentView.swift 抽出 gridInputHandling modifier
//  原位置 ContentView.swift:1744-1862
//  V4.10.0 引入——把 .onDeleteCommand + .focusable + 11 个 .onKeyPress 打包
//

import SwiftUI

// MARK: - V4.10.0: grid input handling extension
//
// 把 .onDeleteCommand + .focusable + 7 个 .onKeyPress（←→ESC / ⌘A / ⌘+ / ⌘- / ⌘0 / ⌘E / Space）打包。
// 同样的"抽到 extension 避免 type-check 超时"模式参考 applySettingsChrome / appLifecycleHooks。
extension View {
    func gridInputHandling(
        actions: MainWindowInputActions
    ) -> some View {
        self
            .onDeleteCommand(perform: actions.delete)
            .focusable()
            .onKeyPress(.leftArrow) {
                if actions.canPrev { actions.prev() }
                return .handled
            }
            .onKeyPress(.rightArrow) {
                if actions.canNext { actions.next() }
                return .handled
            }
            .onKeyPress(.escape) {
                if actions.hasSelection {
                    actions.escape()
                    return .handled
                }
                return .ignored
            }
            // 空格键进入沉浸式查看——无选中时不响应
            .onKeyPress(.space) {
                if actions.hasSelectedPhoto {
                    actions.space()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("a", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    // V3.6.52: 用 selection.settingAll(in:) 替手写 Set 构造
                    actions.selectAll()
                    return .handled
                }
                return .ignored
            }
            // V4.0.0.6: ⌘+ / ⌘- 缩放快捷键（缩放搬到侧栏顶部后必须配快捷键）
            .onKeyPress("+", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.zoomIn()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("-", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.zoomOut()
                    return .handled
                }
                return .ignored
            }
            // V4.15.0: ⌘0 reset zoom（macOS Photos/Finder 标准）—— 恢复 storedThumbnailSize
            .onKeyPress("0", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.resetZoom()
                    return .handled
                }
                return .ignored
            }
            // V4.17.0: ⌘E 导出（macOS Finder 标准）—— 走 batchExport 路径，
            //   单张多张都弹 NSOpenPanel 选目录
            .onKeyPress("e", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.export()
                    return .handled
                }
                return .ignored
            }
            // V4.49.1: ⌘↩ Return 进入沉浸式查看（macOS Photos 标准）
            //   Photos.app 用 Return 键进入全屏图片——快捷键 ⌘↩ 标准
            // V6.58 (audit P1.8): 之前无条件 onReturn() — 无选或多选时按 Enter 也进 immersive
            //   (无选时不该进, 多选时不应作为 1 张处理)
            //   现在 gate: 必须有 selection (hasSelection) 才进; 多选留给 caller 内部判断
            .onKeyPress(.return) {
                guard actions.hasSelection else { return .ignored }
                actions.returnKey()
                return .handled
            }
            // V4.37.2: ⌘[ / ⌘] 上下张切换
            //   Photos.app 用 ←→ 方向键（gridInputHandling 已有）
            //   与方向键共享上一张/下一张路径
            .onKeyPress("[", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    if actions.canPrev { actions.prev() }
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("]", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    if actions.canNext { actions.next() }
                    return .handled
                }
                return .ignored
            }
    }
}
