//
//  MultiSelectMath.swift
//  ImageGallery
//
//  Pure multi-select click math.
//  This layer accepts UUIDs and ClickModifier values so tests do not need
//  SwiftData, AppKit events, or SwiftUI views.
//

import Foundation

// MARK: - 输入枚举

/// macOS 不会同时产生 ⌘+⇧（互斥），所以 plain / command / shift 三选一。
/// 调用方从 NSEvent.modifierFlags 转：
///   if .command { .command }
///   else if .shift { .shift }
///   else { .plain }
enum ClickModifier: Equatable {
    case plain
    case command
    case shift
}

// MARK: - 输出枚举

/// 不同 case 走不同的状态更新路径：
/// - singleSelect: 设 selectedPhotoID + 清空 multi-select
/// - toggleMultiSelect: 只更新 selectedIDs，不动 selectedPhotoID
/// - rangeSelect: 更新 selectedIDs（从 lastSelectedID 到 targetID 的范围），selectedPhotoID = nil
enum TapOutcome: Equatable {
    case singleSelect(SelectionState)
    case toggleMultiSelect(SelectionState)
    case rangeSelect(SelectionState)
}

// MARK: - 纯函数

/// 多选交互数学。
/// - plain click: 单选，清空多选，设 selectedPhotoID
/// - ⌘+click: toggle 该 photo 是否在多选中，清掉 selectedPhotoID
/// - ⇧+click: 从 lastSelectedID 到当前 photo 的范围选择，selectedPhotoID = nil
///
/// 关键不变量：
/// 1. ⌘+点击也清掉 selectedPhotoID（用户可见行为：详情面板隐藏）
/// 2. ⇧+click 的 lastSelectedID = nil 退化路径：selectedIDs = [targetID]
enum MultiSelectMath {

    /// 调用方需提供 photoIDs: [UUID]——⇧+click 时用 photoIDs.firstIndex(of:) 计算范围。
    /// plain / ⌘+click 时 photoIDs 会被忽略。
    static func handleTap(
        state: SelectionState,
        photoID: UUID,
        modifier: ClickModifier,
        photoIDs: [UUID]
    ) -> TapOutcome {
        var s = state
        switch modifier {
        case .command:
            // ⌘+点击：toggle 多选
            if s.selectedIDs.contains(photoID) {
                s.selectedIDs.remove(photoID)
            } else {
                s.selectedIDs.insert(photoID)
            }
            s.lastSelectedID = photoID
            s.selectedPhotoID = nil
            return .toggleMultiSelect(s)

        case .shift:
            // ⇧+点击：范围选择
            s.selectedIDs = computeRangeSelection(
                photoIDs: photoIDs,
                lastID: s.lastSelectedID,
                targetID: photoID
            )
            s.lastSelectedID = photoID
            s.selectedPhotoID = nil  // ⇧+点击不激活详情面板
            return .rangeSelect(s)

        case .plain:
            // 普通单击：单选 + 清空多选
            s.selectedIDs = [photoID]
            s.lastSelectedID = photoID
            s.selectedPhotoID = photoID
            return .singleSelect(s)
        @unknown default: return .singleSelect(s)
        }
    }

    /// 输入改为 photoIDs: [UUID]（不依赖 [Photo]），便于测试
    /// - lastID 和 targetID 都在 photoIDs：返回 [lower...upper] 的所有 ID
    /// - 退化路径（任一不在 photoIDs）：返回 [targetID]
    /// 注意：调用方应自行把 lastSelectedID = targetID（保持原行为）
    static func computeRangeSelection(
        photoIDs: [UUID],
        lastID: UUID?,
        targetID: UUID
    ) -> Set<UUID> {
        guard let lastID,
              let lastIdx = photoIDs.firstIndex(of: lastID),
              let currentIdx = photoIDs.firstIndex(of: targetID) else {
            return [targetID]
        }
        let lower = min(lastIdx, currentIdx)
        let upper = max(lastIdx, currentIdx)
        return Set(photoIDs[lower...upper])
    }
}
