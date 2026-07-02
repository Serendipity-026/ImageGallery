//
//  ImageGalleryUndoManager.swift
//  ImageGallery
//
//  V3.5 Phase 1 Step 4：撤销/重做管理器。
//  V3.6：删除走回收站（RecycleBinService），撤销管理器只服务于其他写操作。
//
//  V6.14.10：重做 — 不用 Foundation.UndoManager, 改自写 stack
//    原因: V6.14.4 发现 Foundation.UndoManager.registerUndo(withTarget:) 跟 Swift Testing
//    @MainActor + ModelContainer + run loop 组合死锁 (BatchTests 60s+ 超时)
//    自写 stack 避开 run loop 交互 (Foundation.UndoManager 观察主 run loop 的
//    NSWindowWillClose / NSWindowDidResignKey notifications, 测试环境不跑这个循环 → 死锁)
//
//  设计要点：
//  - 自写 [Entry] undo/redo stack, 50 步限制
//  - @MainActor + @Observable (同 V3.5)
//  - API 跟旧版兼容: registerAction / undo / redo / canUndo / canRedo / 描述
//  - 接受调用方传 action + undo 闭包, 不强捕获 self (调用方用 [weak self])
//  - V6.35.3: 可选 coalesceId + 时间窗合并 — 连续 1s 内同 op 合并成 1 个 undo entry
//    (Photos.app 行为: 连转 5 张图 = 1 个 undo entry, 撤销整批)
//
//  当前支持的撤销操作：
//  - 重命名
//  - 打标签
//  - 收藏切换
//  - 移动到文件夹 (V6.14.10 恢复 batchMove / performMove undo)
//  - 旋转 (V6.22.1, V6.35.3 coalesceId="rotate")
//  - 评分 (V5.x batchSetRating, V6.35.3 coalesceId="rate")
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

    // V6.14.10: 自写 stack, 不用 Foundation.UndoManager
    //   entry 持 3 个闭包: 描述 + undo + redo
    //   强引用环仍存在 (caller 闭包可能捕获 self), 但 50 步上限, 不无限增长
    //   关键差异: 无 run loop 交互, 测试环境不卡
    // V6.35.3: 加 coalesceId + timestamp — 连续同 op 合并
    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []
    private let maxLevels: Int = 50
    // V6.35.3: coalesce 时间窗 — 1s 内同 coalesceId 合并
    private let coalesceWindow: TimeInterval = 1.0

    init() {
        updateState()
    }

    /// 撤销
    func undo() {
        guard let entry = undoStack.popLast() else { return }
        entry.undo()
        redoStack.append(entry)
        if redoStack.count > maxLevels {
            redoStack.removeFirst()
        }
        updateState()
    }

    /// 重做
    func redo() {
        guard let entry = redoStack.popLast() else { return }
        entry.redo()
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
    private func updateState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        undoDescription = undoStack.last?.description ?? ""
        redoDescription = redoStack.last?.description ?? ""
    }
}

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
