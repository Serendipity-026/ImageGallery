//
//  ImageGalleryUndoManager+Environment.swift
//  ImageGallery
//
//  V6.159.2: 抽 EnvironmentValues extension + UndoManagerEnvironmentKey → 独立 file
//    - struct UndoManagerEnvironmentKey: EnvironmentKey — 改 internal (跨 file 可见)
//    - extension EnvironmentValues: undoManager 访问器 (get/set) — 让 @Environment 拿到
//    - 跟 V6.156 / V6.157 范式一致: 顶层类型/extension 整块抽到独立 file
//    - 主 file 242 → 227 (-15 行, -6%)
//    - 业务 0 改动, @Environment(\.undoManager) 引用不变
//

import SwiftUI

// MARK: - SwiftUI Environment 集成

/// 让任何子 View 通过 @Environment 拿到 undoManager
/// （V3.5 Phase 2：被 DetailView 的"添加/移除标签"、"重命名" 撤销逻辑使用）
struct UndoManagerEnvironmentKey: EnvironmentKey {
    @MainActor static let defaultValue: ImageGalleryUndoManager? = nil
}

extension EnvironmentValues {
    /// 撤销/重做管理器（可选，调用前需检查 nil）
    var undoManager: ImageGalleryUndoManager? {
        get { self[UndoManagerEnvironmentKey.self] }
        set { self[UndoManagerEnvironmentKey.self] = newValue }
    }
}
