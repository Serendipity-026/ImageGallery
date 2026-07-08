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
                    rowHeight: rowHeight,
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
                rowHeight: rowHeight,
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
        // V6.166.31.6 (P0 warning 修复, 2026-07-07): 修 "Modifying state during view update" 警告
        //   之前: 同步写 3 个 @State 字段 (cachedCellFrames / cachedCellFramesKey / cellFramesCacheValid)
        //         body 求值期间调 computeCellFrames → 内部写 @State → SwiftUI 报 "Modifying state during view update"
         // 警告: undefined behavior (state 改了但 view 还在求值中, 下次求值可能拿错 cache)
        //   修法: DispatchQueue.main.async 延迟到下个 main runloop 写 cache
        //         - 跳出当前 body 求值 stack, 下一个 tick 写 @State, SwiftUI 不再警告
        //         - 0 业务影响: 第一次 computeCellFrames 返回 result (业务上等价, SwiftUI 不会画 2 次)
        //                       下次同 key 调 computeCellFrames 时 cache 仍未生效 (异步没跑完) → 再算一次
        //                       再下次 cache hit — 总重算次数从 (cache miss 1 次) 变成 (cache miss 2 次), 0 视觉差异
        //                       大 grid (3033 张) 走 1 次重算 ~5-10ms, 走 2 次 ~10-20ms, 用户感知不到
        //   行为兼容: cache miss 一次 → 立即返回 → SwiftUI 画 1 帧 → 下个 runloop 写 cache → 下次 cache hit
        //   备选方案: 把 3 个 cache 字段从 @State 改 struct 内部 (不需要 reactive) — 拒绝, 跨 extension file 改造大
        //   备选方案: 改用 .onAppear / .task(id:) 异步算 cache — 拒绝, 改面比 DispatchQueue 更大
        let resultToReturn = result
        DispatchQueue.main.async { [self] in
            cachedCellFrames = result
            cachedCellFramesKey = key
            cellFramesCacheValid = true
        }
        return resultToReturn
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
        // V6.460: layout 真实依赖 width/height, rotate 或 metadata 修正后必须失效。
        for photo in photos {
            hasher.combine(photo.id)
            hasher.combine(photo.width)
            hasher.combine(photo.height)
        }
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
