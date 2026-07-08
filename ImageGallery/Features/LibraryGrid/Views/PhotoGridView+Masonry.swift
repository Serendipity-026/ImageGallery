//
//  PhotoGridView+Masonry.swift
//  ImageGallery
//
//  V6.128.2: 抽 masonryRowsView (V5.29 接入 GridLayout + PhotoGridLayoutView) 到独立 file
//    跟 V6.119-127 范式平行 — extension 跨 file 抽 @ViewBuilder private func 范式
//    0 业务改动, 1 private func 抽走
//
//  关联字段:
//    - GridLayout (Models/GridLayout.swift, V5.29 纯函数) — 算 row
//    - PhotoGridLayoutView (Views/Detail/PhotoGridLayoutView.swift, V5.29 抽的渲染) — masonryRowsView 调它
//    - CellContextMenuModifier (V6.94.1 P0 #3) — PhotoGridLayoutView cell 上挂
//    - @State collapsedGroups (主 file) — V6.95.16 (V-5 T9) 折叠段
//

import Foundation
import SwiftUI

extension PhotoGridView {
    // V5.29: masonryRowsView 接入 GridLayout (纯函数) + PhotoGridLayoutView (渲染)
    //   - 之前: 80 行 (内嵌 groupIntoRows + LazyVStack + MasonryRowView 调用)
    //   - 现在: 20 行 (GridLayout + PhotoGridLayoutView)
    // V6.462: GridLayout 恢复 macOS Photos "所有照片" 风格 fixed-column grid。
    //   - rowHeight 是目标缩略图档位
    //   - GridLayout 根据 availableWidth 算固定列数和统一 cellSize
    //   - 满行 item 数稳定, 末行自然靠左
    @ViewBuilder
    func masonryRowsView(
        photos: [Photo],
        availableWidth: CGFloat,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        cellSpacing: CGFloat,
        // V5.18: date caption 开关
        showDateCaption: Bool,
        // V5.39.7: 透传排序模式 (决定 .dropDestination 是否启用) + 重排回调
        //   @escaping 必加——closure 跨 View body 调用, Swift 要求显式标
        sortOption: SortOption,
        onReorder: @escaping () -> Void
    ) -> some View {
        let layout = GridLayout(
            availableWidth: availableWidth,
            rowHeight: rowHeight,
            cellSpacing: cellSpacing,
            layoutMode: layoutMode
        )
        let rows = layout.computeRows(from: photos)
        // V5.39.1: 去掉内层 ScrollView——之前 masonryRowsView 包了 ScrollView { PhotoGridLayoutView },
        //   与外层 masonryFlatLayout 的 ScrollView 嵌套, 导致 LazyVStack spacing 被吞 (row 间无视觉间距)
        //   改为直接返回 PhotoGridLayoutView, 由外层 ScrollView 统一滚动
        // V5.39.7: 内部 onReorder 闭包——增 reorderRefreshTrigger 触发 .onChange → recomputePhotos
        //   @State 在同 struct 闭包内可直接修改 (SwiftUI 关键洞察)
        //   caller (ContentView) 的 onReorder 透传到这里被忽略——此内部闭包才是真正的 trigger
        let internalReorder: () -> Void = {
            self.reorderRefreshTrigger = UUID()
        }
        PhotoGridLayoutView(
            rows: rows,
            rowSpacing: rowSpacing,
            cellSpacing: cellSpacing,
            showDateCaption: showDateCaption,
            photos: photos,
            // V5.39.7: 透传到 PhotoGridLayoutView → PhotoRowView → PhotoThumbnailView
            //   在 photos 之后, selection 之前——SwiftUI call site 顺序约束
            sortOption: sortOption,
            onReorder: internalReorder,
            // V5.46: 透传布局模式 (决定 .fill vs .fit letterbox)
            layoutMode: layoutMode,
            selection: selection,
            folders: folders,
            allTags: allTags,
            retentionDays: retentionDays,
            onTap: handleTap,
            onDoubleTap: onDoubleTap,
            onShowInfo: onShowInfo,
            onDelete: onDelete,
            // V6.22.1 (P2 #2): 旋转回调 — 透传 ContentView 传的 { model.rotateSelected(clockwise:) }
            onRotate: onRotate,
            onMarkup: onMarkup,
            // V6.310: 透传 settings (self.settings — PhotoGridView 字段, V6.305 加的)
            settings: self.settings
        )
    }
}
