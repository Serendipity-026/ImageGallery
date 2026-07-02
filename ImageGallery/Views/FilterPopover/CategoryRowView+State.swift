//
//  CategoryRowView+State.swift
//  ImageGallery
//
//  V6.141.1: 抽 CategoryRowView 状态更新 (update + setActive + setExpanded) → CategoryRowView+State.swift
//    跟 V6.119-140 范式一致 — 跨 file extension 抽业务 func 段
//    抽 1 段 (L188-L224, 37 行) — V4.83.0 / V5.9 状态更新业务
//    含: MARK + update (V5.76 改 always-occupy 模式) + setActive (V5.63-2 兼容性) + setExpanded (V5.63-2)
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - CategoryRowView (主 file final class NSView) — 跨 file extension 共享 instance
//    - countBadge / countBadgeBg (主 file NSView 子视图) — update 改 stringValue + bg color
//    - isActive / isExpanded (主 file Bool 状态) — setActive / setExpanded 改
//    - PopoverStyle.categoryRowCountBadgeOpacity (DesignTokens) — badge 透明度
//

import Foundation
import AppKit

extension CategoryRowView {
    // MARK: - 更新

    /// V4.83.0: 增量更新 count/summary——rebuild 时调用
    ///   - count 0: badge 透明 (clear bg) + 空字, 仍占位 22pt——不改变 stack layout, 防止视觉位移
    ///   - rating 类别用 summary（如 "≥4星"）优先于 count
    /// V5.76: 改 always-occupy 模式——之前 isHidden=true 移除 stack, title 长度变化导致视觉重心左移
    ///   现在 badge 永远在 layout 里, 只切 stringValue + bg color, layout 不变
    func update(count: Int, summary: String? = nil) {
        if let summary = summary {
            countBadge.stringValue = summary
            countBadgeBg.layer?.backgroundColor = NSColor.controlAccentColor
                .withAlphaComponent(PopoverStyle.categoryRowCountBadgeOpacity).cgColor
        } else if count > 0 {
            countBadge.stringValue = "\(count)"
            countBadgeBg.layer?.backgroundColor = NSColor.controlAccentColor
                .withAlphaComponent(PopoverStyle.categoryRowCountBadgeOpacity).cgColor
        } else {
            // V5.76: count=0 时 bg 透明 + 空字, view 仍占位 22pt 不变 stack layout
            countBadge.stringValue = ""
            countBadgeBg.layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    // MARK: - V5.9: 三态视觉切换

    /// V5.9: 外部（coordinator）切换 active 状态——子 popover 打开时 true
    ///   关闭 active 由 coordinator 在 popoverDidClose 回调
    /// V5.63-2: unified popover 模式下不再使用——保留字段兼容性
    func setActive(_ active: Bool) {
        isActive = active
    }

    /// V5.63-2: section 展开/折叠状态切换——chevron 旋转 0°→90° 动画
    ///   独立于 setActive——用 expand 状态做轻量视觉反馈 (6% accent bg)
    func setExpanded(_ expanded: Bool) {
        isExpanded = expanded
    }
}
