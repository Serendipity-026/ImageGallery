//
//  SidebarView+Body.swift
//  ImageGallery
//
//  V6.133.3: 抽 SidebarView.bodyContent (var body) 到独立 file
//    跟 V6.119-132 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 / V6.126.3 / V6.127.3 / V6.128.3 / V6.130.2 / V6.132.2 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (View protocol requirement)
//
//  关联字段:
//    - @State / @Query / @Binding / @AppStorage 全部在主 file (property wrapper 不可 extension 内 declare)
//    - sidebarContent (V6.133.2 抽到 +Content.swift) — bodyContent 调它
//    - isMoreExpanded / isAlbumsExpanded / isSmartFoldersExpanded / isFoldersExpanded / isTagsExpanded
//      @AppStorage (主 file) — accessibilityValue 算 5 段展开数
//    - @Environment(\.colorScheme) colorScheme (主 file) — V6.95.3 注入
//    - Copy.a11ySidebarLabel / a11ySidebarSectionCount (Models/UI/Copy+Settings.swift) — a11y landmark
//    - V6.125 a11y P1 整体 landmark 范式
//

import Foundation
import SwiftUI

extension SidebarView {
    var bodyContent: some View {
        // V4.1.0f: 侧栏完全"无 UI"——hide 按钮搬回主工具栏
        //   视觉上侧栏直接从 section header 开始（更紧凑）
        // V5.31: .regularMaterial → .bar——更 subtle, 镜像 macOS Photos 风格
        //   - .regularMaterial: 明显雾化, light 模式偏灰白 (V4.1.0d 加)
        //   - .bar: macOS 标准 sidebar 材质, 微妙 vibrancy, light 模式近透明
        //   - Photos.app sidebar 是 .bar 类似质感 (系统 thin material)
        // V4.21.0 撤回历史: 试过 .glassEffect(.regular) 有 outline 痕迹, 不再试
        sidebarContent
            // V6.125 (a11y P1): sidebar 整体 a11y landmark
            //   .contain 保留 child focus (SidebarRow / SidebarSectionHeader a11y 不受影响)
            //   value 算 5 个 section 展开数量, 动态朗读 "3 / 5 段展开"
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Copy.a11ySidebarLabel)
            .accessibilityValue(
                Copy.a11ySidebarSectionCount(
                    [isMoreExpanded, isAlbumsExpanded, isSmartFoldersExpanded, isFoldersExpanded, isTagsExpanded].filter { $0 }.count,
                    total: 5
                )
            )
            .accessibilityAddTraits(.isHeader)
            .background(.bar)
            // V6.P3.1 (Phase 3 sidebar 打磨, 2026-07-07): sidebar 右侧 0.5pt hairline divider
            //   范式: macOS Sonoma+ System Settings sidebar 跟 content 区段间有 1px hairline
            //         系统走 .separator color, 0.5pt frame, 亮色 transparent 偏黑 8%, 暗色 transparent 偏白 12%
            //         visual 视觉锤: 让 sidebar 跟 content 区段明确分离, 不会"模糊分界"
            //   0 业务改动: 仅 1 行 overlay, sidebar / content / sidebar hit test 不变
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(.separator)
                    .frame(width: 0.5)
            }
    }
}
