//
//  ImageGalleryUndoManager+View.swift
//  ImageGallery
//
//  V6.159.4b: 抽 extension View exposeUndoManager → 独立 file
//    - func exposeUndoManager(_:) — V4.7.0 NEW ContentView body 辅助 modifier
//      .focusedSceneValue(\.imageGalleryUndoManager, manager) 包装
//      抽到独立 extension 避免 ContentView body 链过长 (V3.6.17/6.23 教训, body 临界点 ~200 行)
//    - 跟 V6.156 / V6.157 范式一致: 顶层 extension 整块抽到独立 file
//    - 主 file 115 → 99 (-16 行, -14%)
//    - 业务 0 改动, .exposeUndoManager(undoManager) 调用不变
//

import SwiftUI

// MARK: - V4.7.0 NEW: ContentView body 辅助 modifier
//
// 把 .focusedSceneValue 抽到独立 extension 避免 ContentView body 链过长
// 触发 SwiftUI type-check 超时（V3.6.17/6.23 教训——body 临界点 ~200 行）
//
// 用法：在 ContentView body 链里加 `.exposeUndoManager(undoManager)`
// 等价于 `.focusedSceneValue(\.imageGalleryUndoManager, undoManager)`
//
extension View {
    /// V4.7.0: 暴露 undoManager 给 Edit menu commands
    /// - Parameter manager: ContentView 持有的 ImageGalleryUndoManager 实例
    /// - Returns: view 修饰了 .focusedSceneValue(\.imageGalleryUndoManager, manager) 的版本
    func exposeUndoManager(_ manager: ImageGalleryUndoManager) -> some View {
        focusedSceneValue(\.imageGalleryUndoManager, manager)
    }
}
