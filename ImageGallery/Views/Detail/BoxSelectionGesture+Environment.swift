//
//  BoxSelectionGesture+Environment.swift
//  ImageGallery
//
//  V6.166.1: 从 BoxSelectionGesture.swift 抽 IsMarqueeActiveKey (EnvironmentKey) + EnvironmentValues extension (L40-L60) 到独立 file.
//  业务边界: Photos 风格圈选激活状态 (V6.17.1) — @Environment 透传到 cell, cell 据此条件禁用 .draggable, 避免圈选时 cell drag preview 干扰.
//  4 维处理: IsMarqueeActiveKey 是 private struct, 抽到独立 file 需变 internal (跟 V6.163.2 enum 跨 file 范式一致).
//

import SwiftUI

// MARK: - V6.17.1: Photos.app 风格圈选判别
/// V6.17.1: 圈选 vs item drag 判别 (Mac/Photos 标准行为)
/// - Photos.app 范式:
///   - plain left-drag 在 selected cell 上 = item drag (拖到 Finder)
///   - plain left-drag 在 unselected cell / 空白区 = 圈选
/// - V6.17.0.4 之前用 ⌥+drag 避开 .draggable 冲突
/// - V6.17.1 改 plain drag, 用这个判别逻辑

/// V6.17.1: 圈选激活状态 — 通过 @Environment 透传到 cell
///   cell 据此条件禁用 .draggable, 避免圈选时 cell drag preview 干扰
struct IsMarqueeActiveKey: EnvironmentKey {
    @MainActor static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// V6.17.1: 圈选进行中 — cell 看到这个就禁掉 .draggable
    var isMarqueeActive: Bool {
        get { self[IsMarqueeActiveKey.self] }
        set { self[IsMarqueeActiveKey.self] = newValue }
    }
}
