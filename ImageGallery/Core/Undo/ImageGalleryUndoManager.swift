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
//  - 收藏切换
//  - 移动到文件夹
//  - 旋转 (coalesceId="rotate")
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

    init() {
        updateState()
    }

    /// 撤销
    func undo() {
        guard let entry = undoStack.last else { return }
        guard entry.undo() else {
            updateState()
            return
        }
        undoStack.removeLast()
        if entry.redo != nil {
            redoStack.append(entry)
            if redoStack.count > maxLevels {
                redoStack.removeFirst()
            }
        }
        updateState()
    }

    /// 重做
    func redo() {
        guard let entry = redoStack.last, let redo = entry.redo else { return }
        guard redo() else {
            updateState()
            return
        }
        redoStack.removeLast()
        undoStack.append(entry)
        if undoStack.count > maxLevels {
            undoStack.removeFirst()
        }
        updateState()
    }

    /// 清空 (app 关闭 / 重置状态时调)
    func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
        updateState()
    }

    // 更新发布状态
    func updateState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        undoDescription = undoStack.last?.description ?? ""
        redoDescription = redoStack.last?.description ?? ""
    }
}
