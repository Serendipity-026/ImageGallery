//
//  ToolbarSoloCluster.swift
//  ImageGallery
//
//  V6.282 (P1 toolbar 视觉分组续): 1 button 1 圆角矩形 grouped background
//   之前 V6.266 + V6.267: 多 .primaryAction 段 SwiftUI 系统自动聚 1 个大圆角矩形
//   bug 截图 (2026-07-03 17:39): 8 个 .primaryAction 段 (导入/删除/快速查看/缩略图+/-/筛选/排序/视图模式)
//     视觉共享 1 个大圆角矩形 grouped background — 用户实测"分不清每个 button 的功能边界"
//   修: 装配层 8 段 .primaryAction → .automatic + 每 button 自画 1 个 6pt 圆角矩形 (.quaternary 30% opacity)
//     - 段间 8pt native SwiftUI gap (跟 V6.262.1 / V6.264 范式一致, 0 visible Divider)
//     - 每 button 视觉锤: 自画圆角矩形, 8 个独立 cluster
//   范式: extension View { .toolbarSoloCluster() } 复用 8 段
//   0 业务代码改动, 0 HStack 内部结构改, 0 placement API 改业务行为
//

import SwiftUI

extension View {
    /// V6.282: toolbar button 1 button 1 圆角矩形 grouped background
    /// - 28×28 frame (跟 LayoutMetrics.toolbarFrame 一致, V6.95.6 范式)
    /// - 6pt cornerRadius + .quaternary 30% opacity (跟 ToolbarButtonStyle bg 范式对齐)
    /// - 段间 8pt native SwiftUI gap (Photos 真版 Sonoma+ 范式, V6.262.1 / V6.264 守则)
    func toolbarSoloCluster() -> some View {
        self
            .frame(width: LayoutMetrics.toolbarFrame, height: LayoutMetrics.toolbarFrame)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(.quaternary.opacity(0.3))
            )
    }
}
