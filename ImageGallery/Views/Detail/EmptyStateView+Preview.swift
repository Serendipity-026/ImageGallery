//
//  EmptyStateView+Preview.swift
//  ImageGallery
//
//  V6.149.2: 抽 EmptyStateView 5 个 #Preview 段 → +Preview.swift
//    5 个 #Preview (L108-L172, 65 行):
//      - 简单空状态: 单 icon + title + subtitle, 无 CTA
//      - 带主 CTA: primaryAction 带系统图标
//      - 带主+次 CTA: 双按钮 (bordered + borderedProminent)
//      - 中性 (空回收站): .neutral style 灰圆形
//      - 错误 (存储不可用): .destructive style 红圆形 + retry CTA
//    之前在 EmptyStateView.swift (主 file, 跟 struct + Style + Action + body 主体 + 计算属性 同 file)
//    抽出理由: 65 行 #Preview 跨 file 抽 — 跟 V6.144 Copy 范式 + 单一职责 (Preview 独立验证, 不影响 production code)
//    范式: #Preview macro (SwiftUI 5.9+) — 顶层 macro, 跨 file 独立存在, 不需要在 struct 内
//    0 业务改动, 5 个 #Preview 跨 file 可见
//
//  关联字段:
//    - EmptyStateView struct (主 file) — stored property
//    - SheetMetrics (Design tokens) — compactWidth / compactHeight / standardWidth / standardHeight
//    - IconNames (Design tokens) — squareAndArrowDown
//

import SwiftUI

#Preview("简单空状态") {
    EmptyStateView(
        icon: "photo",
        title: "选择一张图片",
        subtitle: "← → 切换 · ⌘+点击 多选 · ⌥+拖动 框选"
    )
    .frame(width: SheetMetrics.compactWidth, height: SheetMetrics.compactHeight)
}

#Preview("带主 CTA") {
    EmptyStateView(
        icon: IconNames.photoOnRectangleAngled,
        title: "还没有图片",
        subtitle: "拖入图片，或点击下方按钮开始添加",
        primaryAction: EmptyStateView.Action(
            label: "导入图片",
            systemImage: IconNames.squareAndArrowDown
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("带主+次 CTA") {
    EmptyStateView(
        icon: "magnifyingglass",
        title: "没有匹配的照片",
        subtitle: "试试其他关键词，或清除搜索",
        primaryAction: EmptyStateView.Action(
            label: "清除搜索",
            systemImage: IconNames.xmarkCircle
        ) {},
        secondaryAction: EmptyStateView.Action(
            label: Copy.viewAll
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("中性 (空回收站)") {
    EmptyStateView(
        icon: "trash",
        title: "回收站是空的",
        subtitle: "删除的图片会在 30 天后自动清除",
        style: .neutral,
        primaryAction: EmptyStateView.Action(
            label: "查看全部",
            systemImage: IconNames.photoOnRectangleAngled
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("错误 (存储不可用)") {
    EmptyStateView(
        icon: "exclamationmark.triangle",
        title: "无法访问存储",
        subtitle: "请检查磁盘权限或重新连接",
        style: .destructive,
        primaryAction: EmptyStateView.Action(
            label: "重试",
            systemImage: IconNames.arrowClockwise
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}
