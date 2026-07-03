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
//  V6.296 (P1 polish toolbar 视觉分组): 改高对比度 + 加 stroke border
//   之前 V6.282: .quaternary.opacity(0.3) — 30% 太淡, 系统 .unified 背景覆盖下视觉 0 分割
//   改: .quaternary.opacity(0.6) bg + .tertiary.opacity(0.4) 0.5pt border
//     - 60% 不透明度让 per-button 圆角矩形在系统 .unified 背景上清晰可见
//     - 0.5pt border 增加 1 button 1 框的视觉边界 (Photos 真版 iOS/iPadOS 范式)
//     - 不改 cornerRadius (6pt) — 跟 V6.282 一致
//   视觉对比:
//     之前: 系统 .unified 1 大框 (主导) + per-button 30% 几乎不可见 → 用户看到 1 大框
//     现在: 系统 .unified 1 大框 (背景) + per-button 60% + 0.5pt border (前景) → 用户看到 N 独立框
//   行为 0 改: button action / shortcut / 视觉锤 100% 等价
//
import SwiftUI

extension View {
    func toolbarSoloCluster() -> some View {
        self
            .frame(width: LayoutMetrics.toolbarFrame, height: LayoutMetrics.toolbarFrame)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(.quaternary.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.tertiary.opacity(0.4), lineWidth: 0.5)
            )
    }
}
