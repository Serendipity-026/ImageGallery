//
//  ImageGalleryUndoManager+Entry.swift
//  ImageGallery
//
//  V6.159.1: 抽 private struct Entry → 独立 file (改 internal)
//    - V6.14.10 自写 stack entry 持 3 闭包: 描述 + undo + redo
//    - V6.35.3 加 coalesceId + timestamp — 连续 1s 内同 op 合并
//    - 跟 V6.158.1 OptionItemView 范式一致: 顶层类型整块抽到独立 file
//    - 主 file 249 → 242 (-7 行, -3%)
//    - 业务 0 改动, Entry 类型引用 [Entry] undoStack/redoStack 不变
//

import Foundation

    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void closure (undo/redo callback), Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct Entry: @unchecked Sendable {
        let description: String
        let undo: () -> Void
        let redo: () -> Void
        let coalesceId: String?  // V6.35.3: 同 op 合并 key (e.g. "rotate"/"rate")
        let timestamp: Date      // V6.35.3: 时间窗比较用
    }
