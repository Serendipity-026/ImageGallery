//
//  ImageGalleryUndoManager+Entry.swift
//  ImageGallery
//
//  Undo stack entry.
//

import Foundation

// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void closure (undo/redo callback), Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch
struct Entry: @unchecked Sendable {
    let description: String
    let undo: () -> Void
    let redo: () -> Void
    let coalesceId: String?  // 同 op 合并 key (e.g. "rotate"/"rate")
    let timestamp: Date      // 时间窗比较用
}
