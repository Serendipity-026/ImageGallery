//
//  PhotoThumbnailView+Types.swift
//  ImageGallery
//
//  V6.127.2: 抽 BadgeColor + CellSelectionState (2 个 file-scope 辅助 type) 合 1 file
//    跟 V6.119-126 范式平行 — struct/enum 抽 file 范式 (跟 V6.125 SettingsView+Appearance+About+AccentSwatch 2-in-1 / 3-in-1 同 pattern)
//    0 业务改动, 2 个 type 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - BadgeColor: 回收站剩余天数 badge 颜色 (V4.1.0), PhotoCellContent.daysLeftBadgeColor(days:) 返回
//    - CellSelectionState: 5 档选中状态机 (V3.6.51 → V6.95.15 加 .focused → V6.95.16.1 加 .hover), PhotoCellContent 全部 cell 渲染调
//    - Surface token (Models/UI/Surface.swift) — CellSelectionState.tintColor 走 Surface.selected / Surface.hover / Surface.selectedStrong
//

import Foundation
import SwiftUI

// MARK: - V6.17.2: nested types 提升到 file-scope (供 PhotoCellContent 引用)
//   之前 nested in PhotoThumbnailView, 跨 sub-view 不行

/// V4.1.0: 剩余天数 badge 颜色 (V3.6.51 重构后)
struct BadgeColor: Sendable {  // V6.323: 加 Sendable (Color 是 Sendable)
    let foreground: Color
    let background: Color
}

/// V3.6.51: 重构——选中状态机 (V5.17 border=0 → V5.26 1.5pt → V5.27 0 → V5.28 1.5pt → V5.99.2 3pt)
/// V6.95.15 (V-5 T2): 5 档状态机 — 加 .hover 跟 .focused
///   5 档视觉对照 (Photos 真版):
///   - .none: 无视觉, 仅 image
///   - .hover: 1.04 scale (V-5 T1)
///     V6.95.16.11 撤回: 之前描述 "1.04 scale + 1pt accent border" — hover border 已删 (用户反馈框选卡片边缘)
///   - .focused: 键盘聚焦 — system focus ring (V6.95.15 恢复 V4.4.6 禁用)
///   - .single: 2pt accent border + 0.10 tint
///   - .multi:  2pt accent border + 0.18 tint + ✓ checkmark
///   优先级: focused > selected > hover (focused 视觉锤最强, 表达键盘可达)
enum CellSelectionState {
    case none
    case single
    case multi
    // V6.95.15: 新加 .focused — 键盘聚焦 (跟 hover 视觉独立, 避免冲突)
    case focused
    // V6.95.16.1 (V-5 P0 hotfix): 加 .hover — 之前 T1 注释写了 .hover case 但 enum 漏加
    //   build error: Type 'CellSelectionState' has no member 'hover' (borderWidth/tintOpacity switch)
    //   注意: 实际 V-5 T1 hover 视觉是通过独立 .overlay(RoundedRectangle.stroke) 实现的 (PhotoThumbnailView line 477)
    //   hover border 1pt 在 overlay 走, 不走 CellSelectionState.borderWidth
    //   但 borderWidth switch 返 1 给 .hover 是死代码 (CellSelectionState.hover 永远不被返回)
    //   保留是为了 enum 完整性 + 未来如果想整合 hover 视觉进 CellSelectionState 时不用再改
    case hover

    /// 2pt——比 3pt 更干净，减少对照片内容的视觉干扰
    var borderWidth: CGFloat {
        switch self {
        case .none:    return 0
        case .hover:   return 1   // hover border (T1, V6.95.15 移过来)
        case .focused: return 2   // focused 跟 selected 同样 2pt
        case .single:  return 2
        case .multi:   return 2
        // V6.178.4: @unknown default 兜底 — 0 (跟 .none 范式一致, 未知 case 无视觉)
        @unknown default: return 0
        }
    }

    /// V6.95.29 (polish P0-1 残部): tintOpacity: Double → tintColor: Color 走 Surface token
    ///   之前 5 档 hardcode Double (0/0/0.06/0.10/0.18) 拼 Color.accentColor.opacity(...)
    ///   改 5 档走 Surface token:
    ///     .none / .hover: Color.clear (0 opacity, 不变)
    ///     .focused: Surface.hover (0.06) — 弱于 selected, 表达"次要选中"
    ///     .single:  Surface.selectedLight (0.15 light / 0.22 dark, 略强于原 0.10)
    ///     .multi:   Surface.selectedStrongLight (0.18 light / 0.26 dark, 略强于原 0.18)
    ///   dark mode 视觉重量自动增强 (0.10→0.22, 0.18→0.26) — 暗色下选中态可见性提升
    ///   是 polish plan P0-1 重点: 'Surface.selected(for:) 已加但 0 处使用, 修起来很容易'
    func tintColor(for colorScheme: ColorScheme) -> Color {
        switch self {
        case .none:    return Color.clear
        case .hover:   return Color.clear
        case .focused: return Surface.hover  // 0.06 跨 light/dark 一致 (跟 hover 复用)
        case .single:  return Surface.selected(for: colorScheme)  // 0.15/0.22
        case .multi:   return Surface.selectedStrong(for: colorScheme)  // 0.18/0.26
        // V6.178.4: @unknown default 兜底 — Color.clear (跟 .none 范式一致, 透明无视觉)
        @unknown default: return Color.clear
        }
    }

    /// V6.P1.2 (Phase 1 缩略图打磨, 2026-07-07): showsCheckmark 永远 false — macOS Photos 无 ✓
    ///   之前 V6.95.15: multi 显示 ✓ checkmark (跟 iOS Photos 范式)
    ///   macOS Photos 真版 (Sonoma+) cell 选中: 无 ✓ icon, 仅 border + tint
    ///     - iOS Photos: 多选 cell 显示 ✓ 圆圈 (触屏交互范式)
    ///     - macOS Photos: 多选 cell 仅 accent border + tint (鼠标交互范式)
    ///   视觉锤: 选中态不靠 ✓, 靠 2pt accent border + accent tint, 跟 Photos 真版一致
    ///   注: 多选跟单选视觉一致, 仅 count badge (toolbar) 区分 (V6.96.14 已有)
    ///   0 业务代码改动 (showsCheckmark caller 仍可调, 但永远返 false)
    var showsCheckmark: Bool {
        false
    }

    // V6.95.51 (P3 清理): 删 checkmarkIcon — 0 reader
    //   V6.95.15 加, 准备按 multi/focused 区分 icon 渲染
    //   实际 V6.95.16 改造走统一 Image(systemName:).symbolRenderingMode(.fill) 直接在 body 写,
    //     没调 .checkmarkIcon (helper)
    //   删除 9 行 + 注释, 字段语义直接 inline 到 PhotoCell 渲染
}
