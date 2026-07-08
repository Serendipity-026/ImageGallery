//
//  BoxSelectionGesture.swift
//  ImageGallery
//
//  V6.17.0: 矩形圈选手势 (真 marquee, 跟 Finder / Photos 一致)
//    V6.17.0 首发: 挂 photoGrid (GeometryReader) + .local — BUG: scroll 之后 rect 跟 cellFrames
//      空间对不上 (rect 在可见区, cellFrames 在 content)
//    V6.17.0.1 fix: 改用 NamedCoordinateSpace, 挂 ScrollView inner content (cellFrames 同空间)
//    之前 V3.5.17 → V3.6.32 5 版迭代都是 "⌥+drag = 全选当前可见" V1 简化版
//    当时 V2 矩形 hit test 跟 cell 的 .draggable (P3.1.2 multi-drag) 抢手势 → 退回 V1
//    现在 cell 布局稳定 + 测试基建齐, 重新接 V2
//
//  仍用 ⌥+drag (跟 V1 兼容, V2 plain drag 见后续)
//
//  跟 cell .draggable 共存策略:
//    - 距离阈值 4pt, 比 .draggable (~10pt) 小, 优先于 item drag 触发
//    - ⌥ 修饰键 = 用户明确意图, 不会跟 plain item drag 冲突
//
//  Hit test: 用 cell 位置 (pre-computed by caller) + rect 包含中心点判断
//    跟 Photos / Finder 一致: rect 包含 cell 中心点 = 选中
//
//  V6.166 BoxSelectionGesture 拆分史 (3 file, 业务 189 → 130, -31%):
//  1. BoxSelectionGesture.swift (本 file, 141 行): 头 + NamedCoordinateSpace extension + CellFrame struct + marqueeSelectionGesture modifier
//  2. +Environment.swift (V6.166.1, 32 行): IsMarqueeActiveKey (EnvironmentKey) + EnvironmentValues 扩展 (V6.17.1 Photos 风格圈选激活状态)
//  3. +Geometry.swift (V6.166.2, 41 行): CellFrame.contains (几何判别) + isStartOnSelectedCell (start point 判别)
//
//  业务段分布: marqueeSelectionGesture (主 modifier, 主 file) + Environment 段 (+Environment) + Geometry 段 (+Geometry)
//  业务 func / struct 段全部抽到独立 extension file
//

import SwiftUI
import AppKit

/// V6.17.0.1: 矩形圈选用的命名 coord space
///   挂 ScrollView 的 inner content, gesture + cellFrames 都用这个 space
///   跟 V6.17.0 .local 区别: 跟 scroll content 同步, scroll 后 hit test 仍准
extension NamedCoordinateSpace {
    static let photoGrid = Self.named("com.iridescent.ImageGallery.photoGrid")
}

/// V6.17.0: 单 cell 的位置 (photoGrid coord space)
///   caller 用 GridLayout + 实际 cellSize 算出来后传入
struct CellFrame: Equatable, Sendable {  // V6.323: 加 Sendable (UUID+CGRect 都 Sendable)
    let id: UUID
    let frame: CGRect  // in photoGrid coordinate space (scroll content)
}


extension View {
    /// V6.17.1: plain left-drag 矩形圈选 (Mac/Photos 范式, 无 ⌥ 修饰符)
    /// - Parameters:
    ///   - isMarqueeActive: 圈选进行中状态 (用于 UI 锁定滚动 + cell .draggable 条件禁用)
    ///   - marqueeRect: 圈选进行中的 rect — caller 在 overlay 显示
    ///   - selection: 选中状态 binding
    ///     - V6.17.1 加: 用于判别 start 是否在 selected cell (决定 marquee vs item drag)
    ///     - 手势结束时全量替换为 rect 内的 cell
    ///   - cellFrames: 预计算的 cell 位置 (photoGrid coord space)
    ///   - marqueeCursorPoint: V6.95.50 加 — 当前 cursor 位置, 给 overlay 显示 floating badge
    func marqueeSelectionGesture(
        isMarqueeActive: Binding<Bool>,
        marqueeRect: Binding<CGRect?>,
        marqueeCursorPoint: Binding<CGPoint?>,
        selection: Binding<SelectionState>,
        cellFrames: [CellFrame]
    ) -> some View {
        simultaneousGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .named("com.iridescent.ImageGallery.photoGrid"))
                .onChanged { value in
                    // V6.22.8 (Bug fix): 恢复 isStartOnSelectedCell (Photos.app 范式)
                    //   V6.22.6 砍掉后, 任何 drag 都启动 marquee — 但 .draggable 在 cell 上跟 marquee
                    //   gesture 竞争, .draggable 用 AppKit NSItemProvider, 会 cancel 父 VStack 的
                    //   DragGesture.onEnded → marquee 选区不应用
                    //   Photos.app 范式: 从已选 cell 拖 = item drag (让 .draggable 接管)
                    //                  从未选 cell / 空白区拖 = marquee (selection 替换)
                    //   配合 PhotoThumbnailView 条件化 .draggable (只有 selected cell 才有)
                    // V6.P1.4 (Phase 1 缩略图打磨, 2026-07-07): 未选 cell 起点 → 先清 selection 再 marquee
                    //   之前: 未选 cell 起点直接 marquee, marquee 结果 union 到已有 selection
                    //     用户体验: 选 5 张 → 拖第 6 张 (未选) → 期望"替换为 6 张" → 实际变成 6 张 (前 5 + 新 1)
                    //     视觉误导 (跟用户意图不符)
                    //   macOS Finder 真版: 从未选 item 拖 = 替换 selection (前 selection 清空)
                    //   改: onChanged 阶段检测 start point, 如果是未选 cell, 立即清 selection
                    //     行为: 5 张已选 → 拖第 6 张 (未选) → 第 1 frame 就清掉前 5 → marquee 从 0 开始 union
                    //   注: 已选 cell 起点仍走 isStartOnSelectedCell = true 路径 (让 .draggable 处理)
                    //   0 业务代码改动 (selection 操作仅 onChanged 阶段清 1 次)
                    let alreadyActive = isMarqueeActive.wrappedValue
                    if !alreadyActive {
                        let startOnSelected = isStartOnSelectedCell(
                            startPoint: value.startLocation,
                            selectedIDs: selection.wrappedValue.selectedIDs,
                            cellFrames: cellFrames
                        )
                        if startOnSelected {
                            return  // 已选 cell: 不启动 marquee, 让 .draggable 处理 item drag
                        }
                        // V6.P1.4: 未选 cell 起点 → 清掉已有 selection (Finder 范式)
                        if !selection.wrappedValue.selectedIDs.isEmpty {
                            selection.wrappedValue = SelectionState()
                        }
                        isMarqueeActive.wrappedValue = true
                    }
                    // 写 rect 给 caller 显示 (start + current 归一化)
                    let start = value.startLocation
                    let current = value.location
                    marqueeRect.wrappedValue = CGRect(
                        x: min(start.x, current.x),
                        y: min(start.y, current.y),
                        width: abs(current.x - start.x),
                        height: abs(current.y - start.y)
                    )
                    // V6.95.50: 写 cursor point 给 caller (Photos 范式: badge 跟 cursor)
                    marqueeCursorPoint.wrappedValue = current
                }
                .onEnded { _ in
                    guard isMarqueeActive.wrappedValue else {
                        isMarqueeActive.wrappedValue = false
                        marqueeRect.wrappedValue = nil
                        return
                    }
                    // V6.95.50 (box select 打磨): hit test rect.contains(cellCenter) → rect.intersects(cellFrame)
                    //   之前: 用 cell 中心点判定 — cell 大小不一致 (masonry 不等宽) 时,
                    //         小 cell 中心点可能在框外但 cell 视觉上在框内 → 漏选
                    //         准确度差 (用户反馈)
                    //   现在: rect 跟 cellFrame 任一相交 → 选中 (Photos / Finder 范式)
                    //   缩 4pt inset 避免边缘 cell 误判
                    if let rect = marqueeRect.wrappedValue {
                        let hitInset: CGFloat = 4
                        let newIDs: Set<UUID> = Set(
                            cellFrames
                                .filter { cell in
                                    return rect.intersects(cell.frame.insetBy(dx: -hitInset, dy: -hitInset))
                                }
                                .map { $0.id }
                        )
                        // V6.P1.3 (Phase 1 缩略图打磨, 2026-07-07): modifier 三档处理
                        //   之前 V6.95.50: 只有 shift (union) / plain (replace) 2 档
                        //   macOS Finder 真版: plain replace / ⇧ union / ⌥ toggle / ⌘∪⇧ subtract
                        //   改: 加 ⌥ toggle (反选框内 cell) — Finder 范式
                        //     行为: 已选 5 张, ⌥+drag 框 3 张 → 3 张未选 → 加进, 5 - (3∩5) = 3 张保留, 加 3 张新 → 6 张
                        //     实现: newIDs.symmetricDifference(existingIDs) — 对称差 (互反)
                        //   ⌘ (command) 暂不实现 (Photos / Finder 真版用 ⌘∪⇧ subtract, V2 加)
                        //   0 业务代码改动 (selection 计算仅多 1 case)
                        let modifiers = NSEvent.modifierFlags
                        let shiftHeld = modifiers.contains(.shift)
                        let optionHeld = modifiers.contains(.option)
                        var newState = SelectionState()
                        if optionHeld {
                            // V6.P1.3: ⌥ + 框选 = toggle (对称差, 跟 Finder 一致)
                            //   已选 ∆ 框内 = 最终 (互反)
                            newState.selectedIDs = selection.wrappedValue.selectedIDs.symmetricDifference(newIDs)
                        } else if shiftHeld {
                            // ⇧ + 框选: 扩展选区 (union, 跟 Finder/Photos 一致)
                            newState.selectedIDs = selection.wrappedValue.selectedIDs.union(newIDs)
                        } else {
                            // plain: 替换 selection (Photos 范式)
                            // V6.P1.4: 实际 V6.P1.4 已 onChanged 阶段清掉, 此处直接用 newIDs
                            newState.selectedIDs = newIDs
                        }
                        if newState.selectedIDs.count == 1 {
                            newState.selectedPhotoID = newState.selectedIDs.first
                            newState.lastSelectedID = newState.selectedIDs.first
                        } else if let last = cellFrames.last(where: { newState.selectedIDs.contains($0.id) })?.id {
                            newState.lastSelectedID = last
                        }
                        selection.wrappedValue = newState
                    }
                    isMarqueeActive.wrappedValue = false
                    marqueeRect.wrappedValue = nil
                    marqueeCursorPoint.wrappedValue = nil
                }
        )
    }

    // V6.95.50: 删 V1 boxSelectionGesture — dead code, 0 引用 (全项目 grep 验证)
    //   原 @available(*, deprecated) 注释说"保留向后兼容"但 V6.17.0 起就 0 调用方
    //   V2 实现 (marqueeSelectionGesture + cellFrames 矩形相交) 才是当前实际路径
    //   删 35 行简化版, 减 1 个未用 @available 警告
}
