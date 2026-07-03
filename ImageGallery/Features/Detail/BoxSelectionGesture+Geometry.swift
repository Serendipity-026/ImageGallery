//
//  BoxSelectionGesture+Geometry.swift
//  ImageGallery
//
//  V6.166.2: 从 BoxSelectionGesture.swift 抽 CellFrame.contains (L41-L46) + isStartOnSelectedCell (L48-L66) 到独立 file.
//  业务边界: 纯函数判别 (无状态) — point 在 cell frame 内 / start 位置是否在 selected cell.
//  跟 marqueeSelectionGesture 主 modifier 业务分工 — modifier 管"圈选手势", 这里管"几何判别".
//
//  V6.17.1 Photos.app 范式判别:
//  - plain left-drag 在 selected cell 上 = item drag (拖到 Finder)
//  - plain left-drag 在 unselected cell / 空白区 = 圈选
//

import SwiftUI

extension CellFrame {
    /// point 是否在 cell frame 内 (用 inset 缩 1pt 边, 避免边缘 cell 误判)
    func contains(_ point: CGPoint) -> Bool {
        return frame.insetBy(dx: 1, dy: 1).contains(point)
    }
}

/// V6.17.1: 纯函数 — start 位置是否在 selected cell 上
/// - 返回 true: 圈选不启动, 让 cell 的 .draggable 处理 (item drag)
/// - 返回 false: 启动圈选
/// - 时间复杂度 O(n) 但 cellFrames < 1000 时纳秒级, OK
func isStartOnSelectedCell(
    startPoint: CGPoint,
    selectedIDs: Set<UUID>,
    cellFrames: [CellFrame]
) -> Bool {
    for cell in cellFrames where cell.contains(startPoint) {
        if selectedIDs.contains(cell.id) {
            return true
        }
        // 在 unselected cell 上 — 圈选 (Photos 范式: 也把这个 cell 加进选区)
        return false
    }
    // 空白区 — 圈选
    return false
}
