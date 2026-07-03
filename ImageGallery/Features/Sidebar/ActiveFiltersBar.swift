//
//  ActiveFiltersBar.swift
//  ImageGallery
//
//  V4.36.x: 已激活筛选的 chip 行
//  - 仅 filterState.isActive 时显示（否则返回 EmptyView）
//  - 横向滚动：folder / tag / shape / rating chip 各 1 个
//  - 每个 chip 有 × 按钮反向删除
//  - 末尾"清除全部"按钮
//
//  V5.61-2: 同类合并——5 folder → 1 个 "folder · 5" chip + Menu 展开 5 个 × 按钮
//    Photos 风格紧凑化——节省横向 ~200pt
//    4 维处理:
//      - folder 5+: Menu 合并 (数量易爆, 合并收益大)
//      - tag 4+:   Menu 合并
//      - shape 1-3: 保留独立 chip (数量稳定, 合并无收益)
//      - rating 1:  保留独立 chip (单值)
//
//  渲染位置：MainLayoutView pathBar slot（ContentView.pathBarPane L731-734）
//  视觉层级：NSToolbar → ActiveFiltersBar → Split → StatusBar
//
//  V6.165 ActiveFiltersBar 拆分史 (3 file, 业务 200 → 130, -35%):
//  1. ActiveFiltersBar.swift (本 file, 126 行): 头 + struct + body (1 ScrollView + 1 ForEach 业务) + #Preview
//  2. +GroupedFilterMenu.swift (V6.165.1, 51 行): 同类合并 chip 容器 (folder 5+ / tag 4+ 合并 Menu)
//  3. +ChipAndHelpers.swift (V6.165.2, 49 行): chip (单 chip 视觉) + folderName/tagName (ID 查找 helper)
//
//  业务 func 段分布: body (ScrollView 业务, 主 file) + groupedFilterMenu (+GroupedFilterMenu) +
//  chip + folderName + tagName (+ChipAndHelpers) — 业务 func 全抽到独立 extension file
//

import SwiftUI

struct ActiveFiltersBar: View {
    @Binding var filterState: FilterState
    let allFolders: [Folder]
    let allTags: [Tag]
    // V6.95.3 (visual V-1.1): colorScheme 注入 — 暗色下 chip 走 Surface.selectedDark
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        if !filterState.isActive {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xsPlus) {
                    // V5.61-2: folder 同类合并——5 个 → 1 个 "folder · 5" chip + Menu 展开
                    if !filterState.folders.isEmpty {
                        groupedFilterMenu(
                            icon: "folder",
                            count: filterState.folders.count,
                            label: "folder"
                        ) {
                            ForEach(Array(filterState.folders), id: \.self) { id in
                                Button {
                                    filterState.remove(.folder(id))
                                } label: {
                                    Label(
                                        folderName(for: id) ?? Copy.unknownFolder,
                                        systemImage: IconNames.folder
                                    )
                                }
                            }
                        }
                    }
                    // V5.61-2: tag 同类合并
                    if !filterState.tags.isEmpty {
                        groupedFilterMenu(
                            icon: "tag",
                            count: filterState.tags.count,
                            label: "tag"
                        ) {
                            ForEach(Array(filterState.tags), id: \.self) { id in
                                Button {
                                    filterState.remove(.tag(id))
                                } label: {
                                    Label(
                                        "#\(tagName(for: id) ?? Copy.unknownTag)",
                                        systemImage: IconNames.tag
                                    )
                                }
                            }
                        }
                    }
                    // V5.61-2: shape 保留独立 chip——数量稳定 (1-3), 合并无收益
                    ForEach(Array(filterState.shapes), id: \.self) { s in
                        chip(
                            icon: s.icon,
                            label: s.label,
                            onRemove: { filterState.remove(.shape(s)) }
                        )
                    }
                    // rating 保留独立 chip——单值
                    if filterState.minRating > 0 {
                        chip(
                            icon: IconNames.starFill,
                            label: Copy.minRatingStars(filterState.minRating),
                            onRemove: { filterState.remove(.rating) }
                        )
                    }
                    // Clear all
                    Button {
                        filterState = .empty
                    } label: {
                        Text(Copy.clearAllFilters)
                            .font(Typography.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.xs)
                    }
                    .buttonStyle(.plain)
                    .help(Copy.activeFiltersClearAllTooltip)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                // V4.56.0: filterState 变化时驱动 chip × 删除动画
                //   仿 V3.6.38 多选 ✓ 圆点动画模式——.animation + .transition 配对
                //   删 chip 时渐出（scale 0.8 + opacity 0）+ springGentle
                // V6.226 audit mark: .animation 写在 ScrollView 内 (audit-business-v4 + animation-hotpath-scan 都标)
                //   保留 Photos 范式: value=filterState 是 Equatable struct, SwiftUI 5+ .animation(value:)
                //   自动 diff 不重渲 cell, 性能 OK. 不强改. 跟 Photos.app 真版 chip 渐入渐出范式一致.
                .animation(Animations.springGentle, value: filterState)
            }
            .background(.bar)
        }
    }
}

#Preview {
    @Previewable @State var s = FilterState(
        folders: [UUID()],
        tags: [UUID()],
        shapes: [.landscape, .portrait],
        minRating: 4
    )
    return ActiveFiltersBar(filterState: $s, allFolders: [], allTags: [])
        .frame(width: 600, height: 40)
}
