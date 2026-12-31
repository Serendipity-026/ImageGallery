//
//  SelectionState.swift
//  ImageGallery
//
//  图片选中状态的值类型，是图片网格中"哪些图片被选中"的唯一真相源。
//
//  设计要点：
//  - 零 SwiftData 依赖，只接 [Photo] 不在结构字段。
//  - 所有方法返回新值（值语义），原值不变——纯函数，可单测
//  - 与 MultiSelectMath.handleTap 协同：seam 负责"点击事件 → 状态转换"，
//    本结构负责"派生查询 + 批量操作"，调用方 thin glue
//

import Foundation

// MARK: - 值类型

/// 图片选中状态。ContentView 唯一持有 `@State private var selection`。
///
/// 三个字段语义：
/// - `selectedIDs`：多选集合（⌘+点击累积；⇧+点击范围选择；⌘A / 框选全量替换）
/// - `lastSelectedID`：范围选择的起点（⇧+点击锚点）
/// - `selectedPhotoID`：当前详情面板对应的图片 ID（nil = 不显示详情面板）
///
/// 关键不变量：
/// - `selectedIDs.count == 1` 时 singleSelectedID 优先用 `selectedIDs.first`
/// - `selectedIDs.count > 1` 时 singleSelectedID 强制为 nil（详情面板对多选隐藏）
/// - `selectedPhotoID` 独立于 selectedIDs：可以"已选 3 张 + 单选过 photo A 后又
///   ⌘+点了 B 触发 selectedPhotoID = nil"的中间态
nonisolated struct SelectionState: Equatable, Sendable {
    var selectedIDs: Set<UUID>
    var lastSelectedID: UUID?
    var selectedPhotoID: UUID?

    init(
        selectedIDs: Set<UUID> = [],
        lastSelectedID: UUID? = nil,
        selectedPhotoID: UUID? = nil
    ) {
        self.selectedIDs = selectedIDs
        self.lastSelectedID = lastSelectedID
        self.selectedPhotoID = selectedPhotoID
    }
}

// MARK: - 派生查询

extension SelectionState {
    /// 完全无选中（多选空 + 详情面板无）
    var isEmpty: Bool {
        selectedIDs.isEmpty && selectedPhotoID == nil
    }

    /// 任意选中（供主图库视图判断是否抑制空状态）
    /// 与 isMultiSelect（count > 1）区别：hasSelection 也包含"只选了 1 张"的态
    var hasSelection: Bool {
        !selectedIDs.isEmpty || selectedPhotoID != nil
    }

    /// 多选模式（>1 张）——DetailPane 用此判断显示 multi vs single 详情面板
    var isMultiSelect: Bool {
        selectedIDs.count > 1
    }

    /// 当前单选 ID（最多 1 张时；多选时为 nil）。
    /// 优先级：selectedIDs.first > selectedPhotoID。
    var singleSelectedID: UUID? {
        selectedIDs.count <= 1 ? (selectedIDs.first ?? selectedPhotoID) : nil
    }

    /// 给定 ID 是否在选中集合中
    func contains(_ id: UUID) -> Bool {
        selectedIDs.contains(id)
    }
}

// MARK: - 批量过滤

extension SelectionState {
    /// Return follows the range anchor, or display order for an unanchored batch.
    @MainActor
    func activationTarget(in photos: [Photo]) -> Photo? {
        if let id = singleSelectedID ?? lastSelectedID,
           (singleSelectedID == id || contains(id)),
           let photo = photos.first(where: { $0.id == id }) {
            return photo
        }
        return photos.first { contains($0.id) }
    }

    /// 在 photos 中查找当前选中的 Photo，保持输入顺序
    /// - Parameter photos: 可见图片列表（已按 sort 排好序）
    /// - Returns: photos ∩ selectedIDs（顺序与 photos 一致）
    /// - Note: 不存在时返回空数组（不抛错）
    func selectedPhotos(in photos: [Photo]) -> [Photo] {
        photos.filter { selectedIDs.contains($0.id) }
    }

}

// MARK: - 状态变更（值语义，返回新 struct）

extension SelectionState {
    /// 空状态常量（用于 `selection = .empty`）
    static let empty = SelectionState()

    /// 单选：清空多选 + 设 selectedPhotoID + 更新 lastSelectedID
    /// - 用途：plain click、方向键切换、DetailView 上一张/下一张
    func selectingSingle(_ id: UUID) -> SelectionState {
        SelectionState(
            selectedIDs: [id],
            lastSelectedID: id,
            selectedPhotoID: id
        )
    }

    /// 全选当前可见（⌘A / ⌥+框选）
    /// - 行为：selectedIDs = photos.allIDs, lastSelectedID = nil, selectedPhotoID = nil
    /// - 与 MultiSelectMath 协同：seam 只处理点击，本方法覆盖"批量替换"路径
    func settingAll(in photos: [Photo]) -> SelectionState {
        SelectionState(
            selectedIDs: Set(photos.map(\.id)),
            lastSelectedID: nil,
            selectedPhotoID: nil
        )
    }
}

// MARK: - 纯函数便捷方法
extension SelectionState {
    /// 单选 photo 查找
    /// - selectedIDs.count > 1 (多选) → nil
    /// - selectedIDs.count <= 1 + singleSelectedID 不在 photos → nil
    /// - selectedIDs.count <= 1 + 命中 → 返回对应 Photo
    func singlePhoto(in photos: [Photo]) -> Photo? {
        guard selectedIDs.count <= 1 else { return nil }
        guard let id = singleSelectedID else { return nil }
        return photos.first(where: { $0.id == id })
    }

    /// 全清空 (值语义, 返回新 struct)
    var cleared: SelectionState {
        SelectionState()
    }

    /// ⌘+点击切换逻辑
    /// - id 在 selectedIDs → 移除
    /// - id 不在 selectedIDs → 加入
    /// - lastSelectedID 始终更新为本次操作的 id (即使被移除也保留作为锚点)
    /// - selectedPhotoID 不变 (与 ⌘+点击不切换详情面板的语义一致)
    func toggling(_ id: UUID) -> SelectionState {
        var newIDs = selectedIDs
        if newIDs.contains(id) {
            newIDs.remove(id)
        } else {
            newIDs.insert(id)
        }
        return SelectionState(
            selectedIDs: newIDs,
            lastSelectedID: id,
            selectedPhotoID: selectedPhotoID
        )
    }

    /// 移除指定 ID
    /// - 从 selectedIDs 删除
    /// - 若 id == lastSelectedID → 清空 lastSelectedID
    /// - 若 id == selectedPhotoID → 清空 selectedPhotoID
    func removing(_ id: UUID) -> SelectionState {
        var newIDs = selectedIDs
        newIDs.remove(id)
        return SelectionState(
            selectedIDs: newIDs,
            lastSelectedID: lastSelectedID == id ? nil : lastSelectedID,
            selectedPhotoID: selectedPhotoID == id ? nil : selectedPhotoID
        )
    }

    /// Keeps only selection state that is still represented by the active
    /// result. This lets organization actions preserve a user's remaining
    /// working set without reviving IDs that a filter has hidden.
    func retainingVisiblePhotoIDs(_ visibleIDs: Set<UUID>) -> SelectionState {
        let retainedIDs = selectedIDs.intersection(visibleIDs)
        let retainedLastSelectedID = lastSelectedID.flatMap {
            retainedIDs.contains($0) ? $0 : retainedIDs.first
        }
        let retainedSelectedPhotoID = selectedPhotoID.flatMap {
            visibleIDs.contains($0) ? $0 : nil
        }
        return SelectionState(
            selectedIDs: retainedIDs,
            lastSelectedID: retainedLastSelectedID,
            selectedPhotoID: retainedSelectedPhotoID
        )
    }
}
