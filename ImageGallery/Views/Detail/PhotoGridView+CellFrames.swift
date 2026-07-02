//
//  PhotoGridView+CellFrames.swift
//  ImageGallery
//
//  Cell frames 缓存 + 命中/失效管理
//  V6.96.36: 从 PhotoGridView.swift 抽出 — 让主 file 收敛到调度层
//    - 134 行 computeCellFrames (含 date grouped + flat 双路径)
//    - 28 行 cellFramesCacheKey (10 维 hash 签名)
//
//  3 个 @State cache 字段 (cross-file extension 必须 internal, 跟 V6.96.33.2 navTick 范式)
//
//  V6.38.2 (P0 perf): computeCellFrames cache — GeometryReader 内 O(n) 重算避免
//    之前每次 GeometryReader 求值 (window resize / zoom / sidebar 显隐 / view mode 切换)
//    都跑 1000+ photos + GridLayout.computeRows + CGRect alloc = ~3000 ops
//    现在 cache hit: O(1). Invalidation: layout 参数 + photos.count + cachedDateGroups.count 变化
//  V6.59 (audit P2.5): 加 photos.map(\.id) hash — 之前只 count, EXIF rotate 后
//    aspectRatio 翻转但 cache hit, stale cell frames
//    + date group 内容 fingerprint — group split/merge 但 count 不变时 stale
//
//  位置精度 (V6.17.0.1):
//    - y 从 0 开始 (photoGrid space = VStack 局部, 顶部是 (0,0))
//    - x 从 gridPadding 开始 (VStack 有 .padding(.horizontal, gridHorizontalPadding), 16pt)
//    - 跟 masonryRowsView 用同一 GridLayout, 保证位置完全一致
//  支持 date grouped (带 section header) + flat 两种 layout
//

import SwiftUI

extension PhotoGridView {
    // V6.17.0: 计算 cell 在 photoGrid 命名 coord space 的 frame — 给 marquee hit test 用
    func computeCellFrames(
        availableWidth: CGFloat,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        cellSpacing: CGFloat,
        gridPadding: CGFloat
    ) -> [CellFrame] {
        // V6.38.2: cache check — 5 layout 参 + photos.count + cachedDateGroups.count + layoutMode + sortOption
        let key = cellFramesCacheKey(
            availableWidth: availableWidth,
            rowHeight: rowHeight,
            rowSpacing: rowSpacing,
            cellSpacing: cellSpacing,
            gridPadding: gridPadding
        )
        if cellFramesCacheValid && key == cachedCellFramesKey {
            return cachedCellFrames
        }

        let cellSize = SquareLayout.cellSize(
            availableWidth: availableWidth,
            rowHeight: rowHeight,
            cellSpacing: cellSpacing
        )
        var result: [CellFrame] = []
        // date header 高度 (DateSectionHeader 32pt key photo + label + Spacing.xl gap)
        // V5.56: DateSectionHeader 32pt; LazyVStack spacing 是 Spacing.xl
        // V6.17.0: 32 + 4 (header padding) + Spacing.xl (section gap) = 估算
        //   简化估算: 实际渲染可能有 padding 微差, V1 接受 ±5pt 误差
        let dateHeaderHeight: CGFloat = 32 + 4 + Spacing.xl

        if sortOption.isDateBased {
            // V5.32: 缓存, 不再每 render 重算
            let groups = cachedDateGroups
            // V6.17.0.1: y 从 0 开始 (photoGrid space 顶部)
            var y: CGFloat = 0
            for group in groups {
                y += dateHeaderHeight
                let rows = GridLayout(
                    availableWidth: availableWidth,
                    rowHeight: cellSize,
                    cellSpacing: cellSpacing,
                    layoutMode: layoutMode
                ).computeRows(from: group.photos)
                for row in rows {
                    // V6.17.0.1: x 从 gridPadding 开始 (VStack 有 horizontal padding 16pt)
                    var x: CGFloat = gridPadding
                    for item in row.items {
                        result.append(CellFrame(
                            id: item.id,
                            frame: CGRect(x: x, y: y, width: item.width, height: row.rowHeight)
                        ))
                        x += item.width + cellSpacing
                    }
                    y += row.rowHeight + rowSpacing
                }
            }
        } else {
            let items = photos.map { photo in
                PhotoGridItem(
                    id: photo.id,
                    aspectRatio: GridLayout.aspectRatio(of: photo),
                    width: 0
                )
            }
            let rows = GridLayout(
                availableWidth: availableWidth,
                rowHeight: cellSize,
                cellSpacing: cellSpacing,
                layoutMode: layoutMode
            ).computeRows(from: items)
            // V6.17.0.1: y 从 0 开始
            var y: CGFloat = 0
            for row in rows {
                // V6.17.0.1: x 从 gridPadding 开始
                var x: CGFloat = gridPadding
                for item in row.items {
                    result.append(CellFrame(
                        id: item.id,
                        frame: CGRect(x: x, y: y, width: item.width, height: row.rowHeight)
                    ))
                    x += item.width + cellSpacing
                }
                y += row.rowHeight + rowSpacing
            }
        }
        // V6.38.2: 写 cache
        cachedCellFrames = result
        cachedCellFramesKey = key
        cellFramesCacheValid = true
        return result
    }

    /// V6.38.2: cellFrames cache key — 5 layout 参 + photos.count + cachedDateGroups.count + layoutMode + sortOption
    ///   任一变化 → cache miss → 重算
    private func cellFramesCacheKey(
        availableWidth: CGFloat,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        cellSpacing: CGFloat,
        gridPadding: CGFloat
    ) -> Int {
        var hasher = Hasher()
        hasher.combine(availableWidth)
        hasher.combine(rowHeight)
        hasher.combine(rowSpacing)
        hasher.combine(cellSpacing)
        hasher.combine(gridPadding)
        hasher.combine(photos.count)
        // V6.59 (audit P2.5): 加 photos.map(\.id) hash — 之前只 count, EXIF rotate 后
        //   aspectRatio 翻转但 cache hit, stale cell frames
        for id in photos.map(\Photo.id) { hasher.combine(id) }  // V6.169.3: 显式根类型 \Photo
        hasher.combine(cachedDateGroups.count)
        // V6.59: date group 内容 fingerprint — group split/merge 但 count 不变时 stale
        for group in cachedDateGroups {
            hasher.combine(group.id)
            hasher.combine(group.photos.count)
        }
        hasher.combine(layoutMode)
        hasher.combine(sortOption)
        return hasher.finalize()
    }
}
