//
//  ImageGalleryUndoManager+View.swift
//  ImageGallery
//
//  View helper for exposing ImageGalleryUndoManager through FocusedValue.
//

import AppKit
import SwiftUI

// MARK: - ContentView body 辅助 modifier
//
// 把 .focusedSceneValue 抽到独立 extension 避免 ContentView body 链过长
// 触发 SwiftUI type-check 超时。
//
// 用法：在 ContentView body 链里加 `.exposeUndoManager(undoManager)`
// 等价于 `.focusedSceneValue(\.imageGalleryUndoManager, undoManager)`
//
extension View {
    /// 暴露 undoManager 给 Edit menu commands
    /// - Parameter manager: ContentView 持有的 ImageGalleryUndoManager 实例
    /// - Returns: view 修饰了 .focusedSceneValue(\.imageGalleryUndoManager, manager) 的版本
    func exposeUndoManager(_ manager: ImageGalleryUndoManager) -> some View {
        focusedSceneValue(\.imageGalleryUndoManager, manager)
            // Join the standard responder chain. NSTextView consumes undo/redo
            // first while editing; these handlers run only when the command
            // reaches the gallery surface.
            .onCommand(Selector(("undo:")), perform: manager.canUndo ? { manager.undo() } : nil)
            .onCommand(Selector(("redo:")), perform: manager.canRedo ? { manager.redo() } : nil)
    }
}
