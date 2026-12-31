//
//  ImageGalleryUndoManager.swift
//  ImageGallery
//
//  Undo/redo manager backed by an app-owned stack instead of Foundation.UndoManager.
//  The custom stack avoids run loop coupling in tests and keeps behavior explicit.
//
//  设计要点：
//  - 自写 [Entry] undo/redo stack, 50 步限制
//  - @MainActor + @Observable
//  - API 跟旧版兼容: registerAction / undo / redo / canUndo / canRedo / 描述
//  - 接受调用方传 action + undo 闭包, 不强捕获 self (调用方用 [weak self])
//  - 可选 coalesceId + 时间窗合并：连续 1s 内同 op 合并成 1 个 undo entry
//    (Photos.app 行为: 连转 5 张图 = 1 个 undo entry, 撤销整批)
//
//  当前支持的撤销操作：
//  - 重命名
//  - 打标签
//  - 移动到文件夹
//  - 旋转 (精确版本、异步结果确认，不合并事务)
//  - 评分 (coalesceId="rate")
//
//  当前不支持（被回收站取代）：
//  - 删除照片（→ 移到回收站；恢复从回收站恢复）
//
import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class ImageGalleryUndoManager {
    // UndoManager 状态（@Observable 自动追踪）
    /// A window can retire its undo prompt when the matching operation leaves the top.
    @ObservationIgnored var onUndoTargetChanged: (() -> Void)?
    @ObservationIgnored private var lastUndoID: UUID?
    private(set) var canUndo: Bool = false
    private(set) var canRedo: Bool = false
    private(set) var undoDescription: String = ""
    private(set) var redoDescription: String = ""

    // 自写 stack，不使用 Foundation.UndoManager。
    var undoStack: [Entry] = []
    var redoStack: [Entry] = []
    let maxLevels: Int = 50
    // coalesce 时间窗：1s 内同 coalesceId 合并。
    let coalesceWindow: TimeInterval = 1.0
    private(set) var isPerformingAsyncOperation = false
    @ObservationIgnored var pendingOperation: Task<Void, Never>?
    private var historyRevision: UInt64 = 0
    private var clearEpoch: UInt64 = 0
    private var pendingEntry: Entry?
    private var invalidatedPendingEntryID: UUID?

    private enum Direction { case undo, redo }

    init() {
        updateState()
    }

    /// 撤销
    func undo() {
        guard !isPerformingAsyncOperation, let entry = undoStack.last else { return }
        if let action = entry.asyncUndo {
            beginAsync(entry: entry, direction: .undo, action: action)
            return
        }
        let revision = historyRevision
        guard entry.undo() else {
            updateState()
            return
        }
        complete(entry: entry, direction: .undo, revision: revision)
        updateState()
    }

    /// Toasts refer to the operation that created them, never whichever
    /// unrelated entry happens to become current after purge or a new edit.
    func undoActionForCurrentEntry() -> () -> Void {
        let entryID = undoStack.last?.id
        return { [weak self] in
            guard let self, let entryID, self.undoStack.last?.id == entryID else { return }
            self.undo()
        }
    }

    /// 重做
    func redo() {
        guard !isPerformingAsyncOperation, let entry = redoStack.last else { return }
        if let action = entry.asyncRedo {
            beginAsync(entry: entry, direction: .redo, action: action)
            return
        }
        guard let redo = entry.redo else { return }
        let revision = historyRevision
        guard redo() else {
            updateState()
            return
        }
        complete(entry: entry, direction: .redo, revision: revision)
        updateState()
    }

    /// 清空 (app 关闭 / 重置状态时调)
    func clear() {
        clearEpoch &+= 1
        prepareForRegistration()
        undoStack.removeAll()
        redoStack.removeAll()
        updateState()
    }

    /// A permanently removed photo cannot safely participate in an inverse.
    /// Drop whole compound entries rather than replaying only part of a batch.
    /// Unrelated history and its redo branch remain available.
    func invalidateHistory(for photoIDs: Set<UUID>) {
        guard !photoIDs.isEmpty else { return }
        undoStack.removeAll { !$0.affectedPhotoIDs.isDisjoint(with: photoIDs) }
        redoStack.removeAll { !$0.affectedPhotoIDs.isDisjoint(with: photoIDs) }
        if let entry = pendingEntry, !entry.affectedPhotoIDs.isDisjoint(with: photoIDs) {
            invalidatedPendingEntryID = entry.id
            pendingOperation?.cancel()
        }
        updateState()
    }

    // 更新发布状态
    func updateState() {
        if lastUndoID != undoStack.last?.id {
            lastUndoID = undoStack.last?.id
            onUndoTargetChanged?()
        }
        canUndo = !isPerformingAsyncOperation && !undoStack.isEmpty
        canRedo = !isPerformingAsyncOperation && !redoStack.isEmpty
        undoDescription = undoStack.last?.description ?? ""
        redoDescription = redoStack.last?.description ?? ""
    }

    /// Registering a new user action starts a new branch. Cancellation is
    /// cooperative: a callback that already committed still reports success,
    /// and completion removes only its own identity, never the new last item.
    func prepareForRegistration() {
        historyRevision &+= 1
        pendingOperation?.cancel()
    }

    private func beginAsync(
        entry: Entry, direction: Direction,
        action: @escaping @MainActor () async -> Bool
    ) {
        let revision = historyRevision
        let epoch = clearEpoch
        let precedingUndoIDs = Set(undoStack.map(\.id))
        pendingEntry = entry
        invalidatedPendingEntryID = nil
        isPerformingAsyncOperation = true
        updateState()
        pendingOperation = Task { @MainActor [weak self] in
            let succeeded = await action()
            guard let self else { return }
            if succeeded {
                self.complete(
                    entry: entry, direction: direction, revision: revision,
                    epoch: epoch, precedingUndoIDs: precedingUndoIDs
                )
            }
            self.pendingOperation = nil
            self.pendingEntry = nil
            self.invalidatedPendingEntryID = nil
            self.isPerformingAsyncOperation = false
            self.updateState()
        }
    }

    private func complete(
        entry: Entry, direction: Direction, revision: UInt64,
        epoch: UInt64? = nil, precedingUndoIDs: Set<UUID> = []
    ) {
        // A late, already-committed redo may normally survive a branch change,
        // but it must never recreate history for permanently deleted photos.
        guard invalidatedPendingEntryID != entry.id else { return }
        switch direction {
        case .undo:
            guard let index = undoStack.firstIndex(where: { $0.id == entry.id }) else { return }
            undoStack.remove(at: index)
            if revision == historyRevision, entry.supportsRedo {
                redoStack.append(entry)
                if redoStack.count > maxLevels { redoStack.removeFirst() }
            }
        case .redo:
            if let index = redoStack.firstIndex(where: { $0.id == entry.id }) {
                redoStack.remove(at: index)
            } else {
                guard let epoch, epoch == clearEpoch else { return }
            }
            guard !undoStack.contains(where: { $0.id == entry.id }) else { return }
            if revision == historyRevision {
                undoStack.append(entry)
            } else if let epoch, epoch == clearEpoch {
                // The redo already committed before a newer action was
                // registered. Preserve it before that new branch, unless an
                // explicit clear discarded the entire history.
                let index = undoStack.firstIndex { !precedingUndoIDs.contains($0.id) } ?? undoStack.endIndex
                undoStack.insert(entry, at: index)
            } else { return }
            if undoStack.count > maxLevels { undoStack.removeFirst() }
        }
    }
}
