//
//  ImageGalleryUndoManager+FocusedValue.swift
//  ImageGallery
//
//  V6.159.3: 抽 FocusedValueKey + extension FocusedValues → 独立 file
//    - struct ImageGalleryUndoManagerFocusedValueKey: FocusedValueKey
//      typealias Value = ImageGalleryUndoManager — V4.7.0 NEW 让 Edit menu commands 访问
//    - extension FocusedValues: imageGalleryUndoManager 访问器 (get/set)
//      .focusedSceneValue(\.imageGalleryUndoManager, undoManager) 暴露
//      @FocusedValue(\.imageGalleryUndoManager) var undoManager 接收
//    - 跟 V6.156 / V6.157 范式一致: 顶层类型/extension 整块抽到独立 file
//    - 主 file 226 → 196 (-30 行, -13%)
//    - 业务 0 改动, .focusedSceneValue / @FocusedValue 引用不变
//

import SwiftUI

// MARK: - FocusedValue 桥接（V4.7.0 NEW：让 Edit menu commands 访问 undoManager）
//
// SwiftUI commands 修饰符在 Scene 层级运行，无法直接拿到 ContentView 的 @State undoManager。
// 用 FocusedValue 桥接：
// - ContentView 用 .focusedSceneValue(\.imageGalleryUndoManager, undoManager) 暴露
// - ImageGalleryApp.commands 用 @FocusedValue(\.imageGalleryUndoManager) 接收
//
// 为什么用 .focusedSceneValue 而非 .focusedValue：
// - .focusedValue 跟随当前 focus（如 TextField 焦点），focus 切走时 key 失效
// - .focusedSceneValue 跟随 window scene，undoManager 是 window 级状态，
//   跨 focus 都应可用（如用户在搜索框输入时也能 ⌘Z 撤销）
//
// 重新刷新的机制：ContentView @State undoManager 改变时（@Observable 自动追踪
// canUndo/canRedo/undoDescription），View 重渲染，.focusedSceneValue 重新应用，
// commands 里的 @FocusedValue 也跟随更新——菜单 label 和 disabled 状态实时联动。
//
struct ImageGalleryUndoManagerFocusedValueKey: FocusedValueKey {
    typealias Value = ImageGalleryUndoManager
}

extension FocusedValues {
    /// 撤销/重做管理器（commands 用）——V4.7.0 NEW
    ///
    /// 在 ContentView 用 `.focusedSceneValue(\.imageGalleryUndoManager, undoManager)` 暴露
    /// 在 commands 用 `@FocusedValue(\.imageGalleryUndoManager) var undoManager` 接收
    var imageGalleryUndoManager: ImageGalleryUndoManager? {
        get { self[ImageGalleryUndoManagerFocusedValueKey.self] }
        set { self[ImageGalleryUndoManagerFocusedValueKey.self] = newValue }
    }
}
