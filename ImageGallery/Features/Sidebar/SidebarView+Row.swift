//
//  SidebarView+Row.swift
//  ImageGallery
//
//  V6.133.1: 抽 sidebarRow (V3.5.8 sidebar row 构造器 — icon + label + count + selection) 到独立 file
//    跟 V6.119-132 范式平行 — extension 跨 file 抽 @ViewBuilder private func 范式 (跟 V6.128.2 masonryRowsView 同 pattern)
//    0 业务改动, 1 private func 抽走
//
//  关联字段:
//    - SidebarRow (Views/Sidebar/SidebarRow.swift, V6.115 抽的 sub-struct) — sidebarRow 实例化
//    - SidebarSelection (Models/SidebarSelection.swift) — selection == target 比对
//    - @Binding var selection (主 file) — { selection = target } 写入
//

import Foundation
import SwiftUI

extension SidebarView {
    /// - label: 显示文字
    /// - count: 右侧计数（nil = 不显示）
    /// - target: 点击后设置的 selection
    /// - iconColor: 图标颜色（nil = secondary 默认；标签用 tag 颜色）
    /// - subtitle: 可选副 caption (V6.P6.1 Phase 6 sidebar/trash 打磨), nil = 不显示
    ///   范式: macOS Sonoma+ Photos 真版 Trash 行 "Recently Deleted (30 days)" 副 caption
    @ViewBuilder
    func sidebarRow(
        icon: String,
        label: String,
        count: Int? = nil,
        target: SidebarSelection,
        iconColor: Color? = nil,
        subtitle: String? = nil
    ) -> some View {
        SidebarRow(
            icon: icon,
            iconColor: iconColor,
            label: label,
            count: count,
            isSelected: selection == target,
            subtitle: subtitle,
            action: { scheduleSelection(target) }
        )
        .tag(target)
    }

    @MainActor
    func scheduleSelection(_ target: SidebarSelection) {
        guard selection != target else { return }
        Task { @MainActor in
            selection = target
        }
    }
}
