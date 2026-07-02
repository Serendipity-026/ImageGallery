//
//  ImageGalleryUndoManager.swift
//  ImageGallery
//
//  V6.159 拆 4 file (主 file 收口):
//    - ImageGalleryUndoManager.swift (本 file, 122 行): 头 + 主 class (状态字段 + stack 字段 + init + undo/redo/clear/updateState) + import
//    - ImageGalleryUndoManager+Entry.swift (V6.159.1, 21 行): struct Entry
//      - 自写 stack entry 持 3 闭包: 描述 + undo + redo + V6.35.3 coalesceId + timestamp
//    - ImageGalleryUndoManager+Environment.swift (V6.159.2, 29 行): struct UndoManagerEnvironmentKey + extension EnvironmentValues
//      - @Environment 拿 undoManager (V3.5 Phase 2)
//    - ImageGalleryUndoManager+FocusedValue.swift (V6.159.3, 47 行): struct ImageGalleryUndoManagerFocusedValueKey + extension FocusedValues
//      - @FocusedValue 桥接 (V4.7.0 NEW 让 Edit menu commands 访问 undoManager)
//    - ImageGalleryUndoManager+Actions.swift (V6.159.4a, 95 行): registerAction + registerUndoOnly
//      - registerAction: 核心 API (执行 action + push undo entry, 含 V6.35.3 coalesce)
//      - registerUndoOnly: V6.29.1 toast 撤销场景
//    - ImageGalleryUndoManager+View.swift (V6.159.4b, 31 行): extension View exposeUndoManager
//      - V4.7.0 NEW ContentView body 辅助 modifier
//      - 抽到独立 extension 避免 ContentView body 链过长 (V3.6.17/6.23 教训, body 临界点 ~200 行)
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
//  V6.159 拆 4 file (4 commit 拆法):
//    V6.159.1: 抽 struct Entry → +Entry.swift (主 file 249 → 242, -3%)
//    V6.159.2: 抽 EnvironmentKey + ext EnvironmentValues → +Environment.swift (主 file 242 → 226, -6%)
//    V6.159.3: 抽 FocusedValueKey + ext FocusedValues → +FocusedValue.swift (主 file 226 → 195, -13%)
//    V6.159.4a: 抽 registerAction + registerUndoOnly → +Actions.swift (主 file 195 → 115, -41%)
//    V6.159.4b: 抽 ext View exposeUndoManager → +View.swift (主 file 115 → 122, +6% 头注释扩展)
//
//  范式: 顶层类型/extension 整块抽到独立 file, 跟 V6.156 / V6.157 / V6.158 范式一致
//    0 业务逻辑改动, 0 调用方变化 (ImageGalleryUndoManager() 直接 init OK)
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
     var undoStack: [Entry] = []
     var redoStack: [Entry] = []
     let maxLevels: Int = 50
    // V6.35.3: coalesce 时间窗 — 1s 内同 coalesceId 合并
     let coalesceWindow: TimeInterval = 1.0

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
    // V6.169.19: private -> internal — +Actions 跨 file 调 (V6.169.18 漏 func)
    func updateState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        undoDescription = undoStack.last?.description ?? ""
        redoDescription = redoStack.last?.description ?? ""
    }
}
