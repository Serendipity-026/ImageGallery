//
//  ImageGalleryUndoManager+Actions.swift
//  ImageGallery
//
//  ImageGalleryUndoManager action registration APIs.
//  registerAction 执行 action 并入栈；registerUndoOnly 用于 action 已完成后的 toast 撤销场景。
//

import Foundation

extension ImageGalleryUndoManager {
    /// 执行操作并注册撤销（核心 API）
    /// - Parameters:
    ///   - description: 操作描述（显示在工具栏 tooltip）
    ///   - action: 实际执行的操作
    ///   - undo: 反向操作（撤销时执行）
    ///   - coalesceId: 可选；同 id + 1s 时间窗内 entry 合并 (最后胜出)
    ///     Photos.app 行为: 连续 rotate 5 张图 = 1 个 undo entry, ⌘Z 一次撤销整批
    ///
    /// 调用方应使用 `[weak self]` 捕获 self，避免强引用环。
    /// retain cycle 仍可能存在，但 50 步上限避免无限增长。
    func registerAction(
        description: String,
        affectedPhotoIDs: Set<UUID> = [],
        action: @escaping () -> Void,
        undo: @escaping () -> Void,
        coalesceId: String? = nil
    ) {
        prepareForRegistration()
        let entry = Entry(
            description: description,
            undo: {
                undo()
                return true
            },
            redo: {
                action()
                return true
            },
            coalesceId: coalesceId,
            timestamp: Date(),
            affectedPhotoIDs: affectedPhotoIDs
        )
        if !isPerformingAsyncOperation, let cid = coalesceId, let last = undoStack.last,
           last.coalesceId == cid,
           Date().timeIntervalSince(last.timestamp) < coalesceWindow,
           let combined = last.coalesced(with: entry) {
            undoStack[undoStack.count - 1] = combined
            redoStack.removeAll()
            action()
            updateState()
            return
        }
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

    /// 注册已完成的 action 的 undo (用于 toast 撤销场景)
    ///   vs `registerAction(action:)` 是 action 立即执行, 此 API 用于 action 已执行完毕
    ///   (例如: batchDelete 已 recycle photos 后, 再 push 一个 undo 闭包进 undoStack)
    ///
    /// - Parameters:
    ///   - description: 操作描述 (显示在工具栏 tooltip / toast 撤销按钮)
    ///   - undo: 反向操作 (撤销时执行)
    ///   - redo: 可选的正向操作；未提供时，不显示重做，避免无效菜单项
    ///   - coalesceId: 可选；同 id + 1s 窗内 entry 合并
    ///
    /// **Photos.app 行为**:
    ///   - 用户点 toast [撤销] 按钮 → 调用 `ImageGalleryUndoManager.undo()`
    ///   - 用户按 ⌘Z → pop undoStack → 调 undo 闭包 (同一效果)
    ///   - ⌘⇧Z (redo): 仅在调用方提供可安全重放的 `redo` 时启用
    func registerUndoOnly(
        description: String,
        affectedPhotoIDs: Set<UUID> = [],
        undo: @escaping () -> Void,
        redo: (() -> Void)? = nil,
        coalesceId: String? = nil
    ) {
        prepareForRegistration()
        let entry = Entry(
            description: description,
            undo: {
                undo()
                return true
            },
            redo: redo.map { redo in
                {
                    redo()
                    return true
                }
            },
            coalesceId: coalesceId,
            timestamp: Date(),
            affectedPhotoIDs: affectedPhotoIDs
        )
        if !isPerformingAsyncOperation, let cid = coalesceId, let last = undoStack.last,
           last.coalesceId == cid,
           Date().timeIntervalSince(last.timestamp) < coalesceWindow,
           let combined = last.coalesced(with: entry) {
            undoStack[undoStack.count - 1] = combined
            redoStack.removeAll()
            updateState()
            return
        }
        undoStack.append(entry)
        if undoStack.count > maxLevels {
            undoStack.removeFirst()
        }
        // 任何新 entry 清空 redo stack (标准 undo 行为)
        redoStack.removeAll()
        updateState()
    }

    /// Registers an already-completed operation whose undo/redo can report a
    /// recoverable failure. The stack advances only when the callback returns
    /// `true`; callers use this for file and database transactions.
    func registerUndoOnlyResult(
        description: String,
        affectedPhotoIDs: Set<UUID> = [],
        undo: @escaping () -> Bool,
        redo: (() -> Bool)? = nil,
        coalesceId: String? = nil
    ) {
        prepareForRegistration()
        // File/database transactions report failures. Do not coalesce them:
        // replacing or partially composing their entries would lose recovery.
        undoStack.append(
            Entry(
                description: description,
                undo: undo,
                redo: redo,
                coalesceId: coalesceId,
                timestamp: Date(),
                affectedPhotoIDs: affectedPhotoIDs
            )
        )
        if undoStack.count > maxLevels {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
        updateState()
    }

    /// Wait for the actual file/database outcome. No coalescing: a partial
    /// async compound inverse cannot safely be retried as one ordinary entry.
    func registerUndoOnlyAsyncResult(
        description: String,
        affectedPhotoIDs: Set<UUID> = [],
        undo: @escaping @MainActor () async -> Bool,
        redo: (@MainActor () async -> Bool)? = nil
    ) {
        prepareForRegistration()
        var entry = Entry(
            description: description, undo: { false }, redo: nil,
            coalesceId: nil, timestamp: Date(), affectedPhotoIDs: affectedPhotoIDs
        )
        entry.asyncUndo = undo
        entry.asyncRedo = redo
        undoStack.append(entry)
        if undoStack.count > maxLevels { undoStack.removeFirst() }
        redoStack.removeAll()
        updateState()
    }
}
