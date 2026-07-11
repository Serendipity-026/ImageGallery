//
//  EmptyStateView+Preview.swift
//  ImageGallery
//
//  Preview coverage for common empty-state configurations.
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
