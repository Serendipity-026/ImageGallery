//
//  PhotoGridView+FlatLayout.swift
//  ImageGallery
//
//  Flat masonry 布局 (filename/size/custom 排序时用, 无日期分组)
//  V6.96.36.3: 从 PhotoGridView.swift 抽出 — 让主 file 收敛到调度层
//    - 105 行 masonryFlatLayout 函数体
//    - VStack 路径 / 5 layout 参 / cellFrames 入参
//    - marquee gesture + overlay (跟 cell frames 同 photoGrid named space, V6.17.0.1 fix)
//    - .scrollPosition(id:) 自动追踪 + .onContinuousHover hot zone (P1-A 基础)
//
//  V5.16: masonry 平铺布局 — filename/size/custom 排序时用
//  V5.18: 平铺视图无日期 header 也无 caption (date grouped 才显示)
//  V5.39.2: grid 左右缩进 16pt — VStack padding 跟 masonryDateGroupedLayout 对齐
//  V5.61-1: .scrollPosition(id:) 自动追踪 — masonryRowsView 内部 Photo .id 锚定
//  V6.17.0.1: 改用 photoGrid named space (挂 VStack) — 跟 cell frames 同空间
//  V6.17.0.3: gesture + overlay 都搬进 VStack — 之前在 Group 跟 cell frames 不同 space 视觉滞后
//    + VStack bounds 限定 gesture — 不会延伸到 sidebar (BUG1 修)
//  V6.17.2: 透传 isMarqueeActive 到 cell — sub-view @Environment 消费
//    圈选时 .draggable 返 nil, 修视觉冲突
//  V6.95.50 (P1-A): 删 .scrollDisabled — Photos 范式边缘自动滚动
//    + onContinuousHover + autoScrollTask (P1-A 简化版, 等 macOS 16 native hot-zone API)
//
//  抽出后 — date grouped / flat layout 完全分离, 主 file masonryRowsView (GridLayout
//  thin wrapper) + handleTap + applyTapOutcome 是最后保留的逻辑
//

import SwiftUI

extension PhotoGridView {
    // V5.16: masonry 平铺布局 (filename/size/custom 排序时用)
    @ViewBuilder
    func masonryFlatLayout(
        availableWidth: CGFloat,
        gridHorizontalPadding: CGFloat,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        cellSpacing: CGFloat,
        cellFrames: [CellFrame]  // V6.17.0.3: 给 VStack 内 gesture + overlay 用
    ) -> some View {
        // V5.61-1: 改用 .scrollPosition(id:)——同 date grouped 模式
        //   masonryRowsView 内部用 ForEach 渲染 Photo, swiftUI 自动找 .id 锚点
        // V6.P1.6: 测 ScrollView viewport 高度 → scrollViewportHeight
        //   .onGeometryChange 用 ScrollView frame (CGRect) 触发, .zero initial 第一次 body 后立即更新
        //   保证 handleAutoScrollTick 拿到的是当前真实 viewport 高, 不是估计值
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                masonryRowsView(
                    photos: photos,
                    availableWidth: availableWidth,
                    rowHeight: rowHeight,
                    rowSpacing: rowSpacing,
                    cellSpacing: cellSpacing,
                    // V5.18: 平铺视图无日期 header 也无 caption
                    showDateCaption: false,
                    // V5.39.7: 透传排序 + 重排回调
                    sortOption: sortOption,
                    onReorder: onReorder
                )
            }
            // V5.39.2: grid 左右缩进 16pt
            .padding(.horizontal, gridHorizontalPadding)
            // V6.17.0.1: photoGrid coord space 挂 VStack — 跟 cell frames 同空间
            //   跟 .padding 一起挂 (named space 覆盖 VStack + padding 的整体)
            .coordinateSpace(.photoGrid)
            // V6.17.2: 透传 isMarqueeActive 到 cell — sub-view @Environment 消费
            //   圈选时 .draggable 返 nil, 修视觉冲突
            .environment(\.isMarqueeActive, isMarqueeActive)
            // V6.17.0.3: gesture + overlay 都搬进 VStack — 之前在 Group (外面),
            //   rect 跟 overlay 不同 space → 视觉滞后
            //   现在都在 photoGrid space, rect 跟 cell 精准对齐
            //   VStack bounds 限定 gesture — 不会延伸到 sidebar (V6.17.0.3 BUG1 修)
            // V6.459.5 (P4 fix, rollback, 2026-07-06): 回退到 marqueeSelectionGesture + BoxSelectionOverlay
            //   之前 V6.459 改 marqueeSelectionGestureV2 + MarqueeSelectionOverlay (新 type 在 Features/PhotoGrid/ 子目录)
            //   现在 V6.459.5: 删 Features/PhotoGrid/ 子目录 (避免 xcodeproj 未注册 + PhotoGridView.stringsdata 重复)
            //                  用项目原生 BoxSelectionGesture + BoxSelectionOverlay (已在 pbxproj 注册)
            //   行为: ⌘/⌥ 拖选支持从 V6.459.4 撤销 — 项目原生 BoxSelectionGesture 仅 plain/⇧ (V6.448 状态)
            //         Photos 真版 ⌘/⌥ 拖选未来可在 BoxSelectionGesture.swift 内补 (不需新建 file)
            //   取舍: 避免 build failure > V6.459 ⌘/⌥ 拖选能力 (后者是 nice-to-have, 前者是 blocker)
            .marqueeSelectionGesture(
                isMarqueeActive: $isMarqueeActive,
                marqueeRect: $marqueeRect,
                marqueeCursorPoint: $marqueeCursorPoint,
                selection: $selection,
                cellFrames: cellFrames
            )
            .overlay {
                if let rect = marqueeRect {
                    inRectCellFramesForOverlay(rect: rect, cellFrames: cellFrames)
                }
            }
            // V6.226 audit mark: .animation 写在 ScrollView/VStack 内 (audit-business-v4 + animation-hotpath-scan 都标)
            //   保留 Photos 范式: value=photos.count 是 Int Equatable, SwiftUI 5+ .animation(value:)
            //   自动 diff 不重渲 cell, 性能 OK. 不强改. 跟 Photos.app 真版 import/delete 渐入渐出范式一致.
            //   大库 666+ 张实测无感 (V3.6 注释 + V5.39 实测).
            .animation(Animations.medium, value: photos.count)
            // V6.P1.7 (Phase 1 框选打磨, 2026-07-07): 排序切换 → cell spring 平滑过渡
            //   改前: 排序变化时 photos 数组全量替换, SwiftUI diff cell.id 重排, 视觉"瞬移"突兀 (用户切换 sort 从"按时间"到"按大小"时所有 cell 瞬间跳位)
            //   改后: .animation(Animations.springGentle, value: sortOption) 加在 ScrollView 内, SwiftUI 5+ .animation(value:)
            //         自动为 cell.frame / masonryRows 隐式 spring 过渡 (response 0.35 + damping 0.85, 跟 Photos 真版切换排序节奏一致)
            //   范式: macOS Photos.app 真版 Library sort picker 切换时, cell 是 smooth reposition 而不是瞬切 — Photos 0.25-0.4s spring
            //   注意: sortOption 是 enum Equatable, value 变化时只跑一次动画 (跟 .value: photos.count 同 .animation(value:) 范式)
            //   0 业务逻辑改动: 仅加 1 行 modifier, masonryFlatLayout / masonryDateGroupedLayout 都不用改 layout 算法
            .animation(Animations.springGentle, value: sortOption)
        }
        // V6.95.50 (P1-A): 删 .scrollDisabled — Photos 范式边缘自动滚动
        //   之前 V6.17.0.4: 锁死 ScrollView 避免 content 跟 mouse 错位
        //   现在: 允许 scroll + 用 TimelineView 检测 cursor 在 ScrollView 边缘 hot zone (30pt)
        //         自动 scrollPosition 滚动, 扩选区到新可见 cell — 大库 (666+ 张) 必备
        //   视觉 lag: rect 跟 content 空间 1:1 移动, 视觉一致 (跟 Photos 真版一致)
        // V5.61-1: masonryRowsView 内部 Photo 渲染用 .id(photo.id) 锚定
        // V6.95.50 (P1-A): ScrollView 边缘 hot zone 自动滚动
        //   onContinuousHover 必须作为 ScrollView 外部 modifier 挂载 (跟 .scrollPosition 同级)
        //   SwiftUI 限制: 不能在 ScrollView builder 内 attach,会跟 content closure 冲突
        //   之前: ScrollView.onContinuousHover { phase in } { LazyVStack } — 编译歧义
        //         (ScrollView 1 个 trailing closure 给 content,onContinuousHover 强制
        //         instance method 走 View extension,SwiftUI 类型推断失败)
        //   现在: ScrollView { LazyVStack }.onContinuousHover { phase in } — modifier 链
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let pos):
                if isMarqueeActive {
                    viewportCursorY = pos.y
                    startAutoScrollIfNeeded()
                } else {
                    viewportCursorY = nil
                    stopAutoScroll()
                }
            case .ended:
                viewportCursorY = nil
                stopAutoScroll()
            }
        }
        .scrollPosition(id: $scrollAnchorID)
        .onChange(of: scrollAnchorID) { _, new in
            guard hasRestoredInitialScroll else { return }
            if let new {
                onScrollAnchorChange(new)
            }
        }
        .onAppear {
            if let anchor = scrollAnchorPhotoID {
                scrollAnchorID = anchor
            }
            hasRestoredInitialScroll = true
        }
        // V6.P1.6: ScrollView viewport 实测 — hot zone 计算依赖 (跟 viewportCursorY 同 .local space)
        //   macOS 14+ API, deployment macOS 15.5 OK
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { _, newSize in
            scrollViewportHeight = newSize.height
        }
    }

    // 2026-07-07: 抽 inRectCellFramesForOverlay 给 .overlay { ... } 调用 —
    //   避免 @ViewBuilder 闭包内的 let 声明 (虽然现代 Swift 支持, 但边界条件 + 嵌套 closure 易踩坑)
    //   行为 0 变化: 计算方式跟原 inline 一致 (intersects + 4pt inset)
    @ViewBuilder
    func inRectCellFramesForOverlay(rect: CGRect, cellFrames: [CellFrame]) -> some View {
        let hitInset: CGFloat = 4
        let inRectCellFrames = cellFrames.filter { rect.intersects($0.frame.insetBy(dx: -hitInset, dy: -hitInset)) }
        BoxSelectionOverlay(
            rect: rect,
            inRectCellFrames: inRectCellFrames,
            cursorPoint: marqueeCursorPoint
        )
    }
}
