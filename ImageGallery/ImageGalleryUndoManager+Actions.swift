//
//  ImageGalleryUndoManager+Actions.swift
//  ImageGallery
//
//  V6.159.4: 抽 registerAction + registerUndoOnly → 独立 file
//    - registerAction: 核心 API — 执行 action + push undo entry (含 V6.35.3 coalesce)
//    - registerUndoOnly: V6.29.1 — 用于 toast 撤销场景 (action 已执行完毕)
//      vs registerAction 是 action 立即执行, 此 API 用于 batchDelete 已 recycle 后
//    - 跟 V6.156 / V6.157 范式一致: 纯 class extension 段抽到独立 file
//    - 主 file 195 → 116 (-79 行, -41%)
//    - 业务 0 改动, registerAction / registerUndoOnly 调用不变
//

import Foundation

extension ImageGalleryUndoManager {
    /// 执行操作并注册撤销（核心 API）
    /// - Parameters:
    ///   - description: 操作描述（显示在工具栏 tooltip）
    ///   - action: 实际执行的操作
    ///   - undo: 反向操作（撤销时执行）
    ///   - coalesceId: V6.35.3 可选 — 同 id + 1s 时间窗内 entry 合并 (最后胜出)
    ///     Photos.app 行为: 连续 rotate 5 张图 = 1 个 undo entry, ⌘Z 一次撤销整批
    ///
    /// **V6.14.10 注意**: 调用方应使用 `[weak self]` 捕获 self, 避免强引用环。
    ///   旧版 Foundation.UndoManager 也有这问题, 但加上 run loop 交互 → 死锁。
    ///   新版无 run loop 交互, 但 retain cycle 仍存在 (测试内存会涨, 50 步上限安全)。
    func registerAction(
        description: String,
        action: @escaping () -> Void,
        undo: @escaping () -> Void,
        coalesceId: String? = nil
    ) {
        // V6.35.3: coalesce 逻辑 — 同 id + 1s 窗内合并
        if let cid = coalesceId, let last = undoStack.last,
           last.coalesceId == cid,
           Date().timeIntervalSince(last.timestamp) < coalesceWindow {
            // 合并: 移除 last, push 新 entry (新 undo/redo 覆盖, timestamp 刷新)
            undoStack.removeLast()
        }
        let entry = Entry(
            description: description,
            undo: undo,
            redo: action,
            coalesceId: coalesceId,
            timestamp: Date()
        )
        undoStack.append(entry)
        if undoStack.count > maxLevels {
            undoStack.removeFirst()
        }
        // 任何新 action 清空 redo stack (标准 undo 行为)
        redoStack.removeAll()

        // 执行实际操作
        action()

        updateState()
    }

    /// V6.29.1: 注册已完成的 action 的 undo (用于 toast 撤销场景)
    ///   vs `registerAction(action:)` 是 action 立即执行, 此 API 用于 action 已执行完毕
    ///   (例如: batchDelete 已 recycle photos 后, 再 push 一个 undo 闭包进 undoStack)
    ///
    /// - Parameters:
    ///   - description: 操作描述 (显示在工具栏 tooltip / toast 撤销按钮)
    ///   - undo: 反向操作 (撤销时执行)
    ///   - coalesceId: V6.35.3 可选 — 同 id + 1s 窗内 entry 合并
    ///
    /// **Photos.app 行为**:
    ///   - 用户点 toast [撤销] 按钮 → 直接调 undo 闭包
    ///   - 用户按 ⌘Z → pop undoStack → 调 undo 闭包 (同一效果)
    ///   - ⌘⇧Z (redo): 此 action 已发生, redo 为 no-op (entry.redo = {})
    func registerUndoOnly(description: String, undo: @escaping () -> Void, coalesceId: String? = nil) {
        // V6.35.3: 同 registerAction, 加 coalesce 逻辑
        if let cid = coalesceId, let last = undoStack.last,
           last.coalesceId == cid,
           Date().timeIntervalSince(last.timestamp) < coalesceWindow {
            undoStack.removeLast()
        }
        let entry = Entry(
            description: description,
            undo: undo,
            redo: {},
            coalesceId: coalesceId,
            timestamp: Date()
        )
        undoStack.append(entry)
        if undoStack.count > maxLevels {
            undoStack.removeFirst()
        }
        // 任何新 entry 清空 redo stack (标准 undo 行为)
        redoStack.removeAll()
        updateState()
    }}
