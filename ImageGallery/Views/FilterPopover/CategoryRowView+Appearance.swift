//
//  CategoryRowView+Appearance.swift
//  ImageGallery
//
//  V6.141.3: 抽 CategoryRowView 外观 (updateAppearance) → CategoryRowView+Appearance.swift
//    抽 1 段 (L190-L222, 33 行) — V5.9 + V5.63-2 四态视觉更新
//    优先级: expanded > active > hover > default
//    V5.63-2: expanded 态新加——6% accent bg (轻量高亮) + primary chevron
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - CategoryRowView (主 file final class NSView) — 跨 file extension 共享 instance
//    - isExpanded / isActive / isHovered (主 file Bool) — updateAppearance 调
//    - backgroundLayer / iconView / titleLabel / chevronView (主 file NSView 子视图)
//      — backgroundColor / contentTintColor / textColor 改
//    - NSColor.controlAccentColor (AppKit) — accent color
//

import Foundation
import AppKit

extension CategoryRowView {
    /// V5.9 + V5.63-2: 四态视觉更新
    ///   优先级: expanded > active > hover > default
    ///   V5.63-2: expanded 态新加——6% accent bg (轻量高亮) + primary chevron
    ///   active 态保持 V5.9 (85% accent, 保留以备子 popover 模式)
    ///   颜色: 背景 / icon / title / chevron
    // V6.169.19: private -> internal — 主 file didSet 调 (V6.141 抽 file 漏改 access, V6.169.18 漏 func 只改 field)
    func updateAppearance() {
        if isExpanded {
            // Expanded 态 (V5.63-2): 6% accent bg + primary 前景——轻量高亮
            //   不复用 V5.9 active 态 (85% accent 太重, 与 Photos 风格不符)
            backgroundLayer.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.06).cgColor
            iconView.contentTintColor = .labelColor
            titleLabel.textColor = .labelColor
            chevronView.contentTintColor = .labelColor  // chevron 高亮 (旋转 90° 后更明显)
        } else if isActive {
            // Active 态 (V5.9): 85% accent bg + 白前景 (macOS Photos 选中风格)
            backgroundLayer.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.85).cgColor
            iconView.contentTintColor = .white
            titleLabel.textColor = .white
            chevronView.contentTintColor = .white
        } else if isHovered {
            // Hover 态: 10% labelColor bg + primary 前景
            backgroundLayer.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.10).cgColor
            iconView.contentTintColor = .labelColor
            titleLabel.textColor = .labelColor
            chevronView.contentTintColor = .secondaryLabelColor
        } else {
            // 默认态: 透明 bg + secondary 前景
            backgroundLayer.layer?.backgroundColor = .clear
            iconView.contentTintColor = .secondaryLabelColor
            titleLabel.textColor = .labelColor
            chevronView.contentTintColor = .secondaryLabelColor
        }
    }
}
