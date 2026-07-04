//
//  ToolbarSoloCluster.swift
//  ImageGallery
//
//  V6.282: toolbar button 1 button 1 圆角矩形 grouped background helper
//   - 28×28 frame (跟 LayoutMetrics.toolbarFrame 一致, V6.95.6 范式)
//   - 6pt cornerRadius + .quaternary 30% opacity (跟 ToolbarButtonStyle bg 范式对齐)
//   - 段间 8pt native SwiftUI gap (Photos 真版 Sonoma+ 范式, V6.262.1 / V6.264 守则)
//
//  V6.283: V6.282 实际没解决 "1 大圆角矩形" 问题 (SwiftUI macOS 14+ 多个连续段自动聚 1 圆角矩形),
//   但 helper 仍被 filter/selection/layout 段使用 (V6.282 commit 内已加 .toolbarSoloCluster()),
//   保留 helper 避免编译错。
//

import SwiftUI

extension View {
    func toolbarSoloCluster() -> some View {
        self
            .frame(width: LayoutMetrics.toolbarFrame, height: LayoutMetrics.toolbarFrame)
            .background(
                // V6.297.3 (P2 polish): cornerRadius 6 → Radius.sm — 走 DesignTokens token 收口
                //   之前 V6.282: cornerRadius 6 字面量 — magic-number-scan LOW
                //   现在: 引用 Radius.sm (V6.162.2 已定义, 跟 Radius.popover / sheet / floating 同一族)
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(.quaternary.opacity(0.3))
            )
    }
}
