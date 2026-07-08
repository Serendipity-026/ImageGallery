//
//  PhotoGridView+DateGroupedLayout.swift
//  ImageGallery
//
//  Date grouped masonry 布局 (sort by date 时用)
//  V6.96.36.2: 从 PhotoGridView.swift 抽出 — 让主 file 收敛到调度层
//    - 157 行 masonryDateGroupedLayout 函数体
//    - VStack 路径 / 5 layout 参 / cellFrames 入参 / cachedDateGroups 内部读
//    - marquee gesture + overlay (跟 cell frames 同 photoGrid named space, V6.17.0.1 fix)
//    - .scrollPosition(id:) 自动追踪 + .onContinuousHover hot zone (P1-A 基础)
//    - 折叠段 (V6.95.16 V-5 T9) + DateSectionHeader 段头代表图 (V5.56/V6.11)
//
//  V5.16: masonry 日期分组布局 — 用 Section + pinnedViews: [.sectionHeaders] sticky header
//  V5.23: sticky date header — Photos Days 视图范式
//  V5.32: 缓存 groupByDate — masonryRowsView 之前每次 body render 重算 O(n log n), 1000+ 张浪费
//  V5.39.2: grid 左右缩进 16pt — VStack padding 跟 masonryFlatLayout 对齐
//  V5.56: DateSectionHeader 32pt key photo — 段头左侧 1 张代表图标识日期组
//  V5.61-1: .scrollPosition(id:) 自动追踪 — 比 V5.60-6 ScrollViewReader 干净
//  V6.11: 全 trashed 时 DateSectionHeader representative = nil — text-only 分支
//  V6.17.0.1: 改用 photoGrid named space (挂 LazyVStack) — 跟 cell frames 同空间, scroll 后 rect 跟得上
//  V6.17.0.3: gesture + overlay 都搬进 LazyVStack — 之前在 Group 跟 cell frames 不同 space 视觉滞后
//    + VStack bounds 限定 gesture — 不会延伸到 sidebar (BUG1 修)
//  V6.17.2: 透传 isMarqueeActive 到 cell — sub-view @Environment 消费
//    圈选时 .draggable 返 nil, 修视觉冲突
//  V6.22.7: 永远不显示日期 caption (用户要求)
//  V6.95.16 (V-5 T9): 折叠段 — collapsedGroups Set 控制, 整段 skip masonryRowsView
//    折叠/展开用 .transition(.opacity.combined(with: .scale(scale: 0.98)))
//    session 状态, 不持久化 (跟 Photos Days 视图行为一致)
//  V6.95.50 (P1-A): 删 .scrollDisabled — Photos 范式边缘自动滚动
//    + onContinuousHover + autoScrollTask (P1-A 简化版, 等 macOS 16 native hot-zone API)
//  V6.95.50 (P0-A + P0-B): 实时计算框内 cell → 实时高亮 + badge 跟 cursor
//    hit test 跟 BoxSelectionGesture.onEnded 一致 (intersects + 4pt inset)
//
//  抽出后 — date grouped / flat layout 完全分离, 未来加 YearGroupedLayout 时范式清楚
//  跟 V5.29 masonryRowsView 接入 GridLayout 范式一致
//

import SwiftUI

extension PhotoGridView {
    // V5.16: masonry 日期分组布局
    // V5.23: sticky date header——用 Section + pinnedViews: [.sectionHeaders]
    @ViewBuilder
    func masonryDateGroupedLayout(
        availableWidth: CGFloat,
        gridHorizontalPadding: CGFloat,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        cellSpacing: CGFloat,
        cellFrames: [CellFrame]  // V6.17.0.3: 给 LazyVStack 内 gesture + overlay 用
    ) -> some View {
        let groups = cachedDateGroups  // V5.32: 缓存, 不再每 render 重算 O(n log n)

        // V5.61-1: 改用 .scrollPosition(id:) 自动追踪——比 V5.60-6 的 ScrollViewReader 干净
        //   SwiftUI 自动把顶部可见 item id 写到 $scrollAnchorID
        //   onChange 回调 onScrollAnchorChange 写回 model (UserDefaults 持久化)
        //   onAppear 首次设 scrollAnchorID = scrollAnchorPhotoID 触发恢复
        // V6.P1.6: 测 ScrollView viewport 高度 → scrollViewportHeight
        //   同 masonryFlatLayout 实装, 让 hot zone 计算用真值, 不依赖 sidebar 宽度经验值
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl, pinnedViews: [.sectionHeaders]) {
                ForEach(groups) { group in
                    Section {
                        // V6.95.16 (V-5 T9): 折叠的段跳过 masonryRowsView (整段 photos 隐藏)
                        //   Photos Days 视图真版: 折叠段完全不渲染, 段头保留 (用户能再点开)
                        //   Section header 仍渲染 (让用户能 toggle 展开)
                        if !collapsedGroups.contains(group.id) {
                            masonryRowsView(
                                photos: group.photos,
                                availableWidth: availableWidth,
                                rowHeight: rowHeight,
                                rowSpacing: rowSpacing,
                                cellSpacing: cellSpacing,
                                // V6.12.12: 砍 .square 后只剩 .squareFit
                                //   现在 always true (所有 mode 都显示 caption)
                                //   保留判断形式方便未来加 mode 时直接改这里
                                showDateCaption: false,  // V6.22.7: 永远不显示日期 caption (用户要求)
                                // V5.39.7: 透传排序 + 重排回调 (拖拽重排依赖)
                                sortOption: sortOption,
                                onReorder: onReorder
                            )
                            // V6.95.16 (V-5 T9): 折叠/展开过渡 — 整段用 .transition(.opacity)
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        }
                    } header: {
                        // V5.56: Key Photo 段头代表图——每组 1 张 32×32 缩略图
                        // 镜像 Photos.app 真版: 段头左侧 1 张小图, 标识该日期组
                        // 内联 representative 选取 (group.photos 已按 importedAt 降序):
                        //   1. 优先非 trashed (避免代表图指向回收站)
                        //   2. fallback group.photos.first (即使全 trashed 也显示某张)
                        // V6.11: 全 trashed 时返 nil (跟 ContentViewModel.representativePhoto 对齐)
                        //   之前 ?? group.photos.first fallback 返 trashed photo 显示灰缩略图
                        //   nil 让 DateSectionHeader 走 text-only 分支 (line 39 init)
                        let representative = group.photos.first(where: { !$0.isInTrash })
                        // V6.95.16 (V-5 T9): 段头加 isCollapsed + onToggle — 整行可点击折叠
                        //   onToggle closure 改 collapsedGroups Set
                        //   段头不被 Section 折叠影响 (Photos 真版: 段头永远在, 内容可隐藏)
                        DateSectionHeader(
                            label: group.label,
                            count: group.photos.count,
                            representative: representative,
                            isCollapsed: collapsedGroups.contains(group.id),
                            onToggle: {
                                withAnimation(Animations.standard) {
                                    if collapsedGroups.contains(group.id) {
                                        collapsedGroups.remove(group.id)
                                    } else {
                                        collapsedGroups.insert(group.id)
                                    }
                                }
                            }
                        )
                            // V5.60-6: 给 header 加 id — .scrollPosition(id:) 锚定 DateGroup.id
                            .id(group.id)
                    }
                }
            }
            // V5.39.2: grid 左右缩进——整组缩进 (包括 DateSectionHeader)
            //   与 cell 容器一致缩进, 视觉上 date header 和 cell 对齐
            .padding(.horizontal, gridHorizontalPadding)
            // V6.17.0.1: photoGrid coord space 挂 LazyVStack — 跟 cell frames 同空间
            .coordinateSpace(.photoGrid)
            // V6.17.2: 透传 isMarqueeActive 到 cell — sub-view @Environment 消费
            //   圈选时 .draggable 返 nil, 修 "cell drag preview 跟 marquee rect 同时显示" 视觉冲突
            .environment(\.isMarqueeActive, isMarqueeActive)
            // V6.17.0.3: gesture + overlay 都搬进 LazyVStack (在 ScrollView 内)
            //   之前在 Group (外面) 跟 cell frames 不同 space → 视觉滞后
            //   现在都在 photoGrid space, rect 跟 cell 精准对齐
            //   LazyVStack bounds 限定 gesture — 不会延伸到 sidebar (BUG1 修)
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
        // V5.61-1: .scrollPosition(id: $scrollAnchorID) 自动追踪顶部可见 item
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
        // V5.61-1: onChange 写回 model (auto-save)——SwiftUI 每次滚动变化都触发
        //   hasRestoredInitialScroll 防止 onAppear 初始化时覆盖 model (loop guard)
        .onChange(of: scrollAnchorID) { _, new in
            guard hasRestoredInitialScroll else { return }
            if let new {
                onScrollAnchorChange(new)
            }
        }
        .onAppear {
            // V5.61-1: 初始恢复——设 scrollAnchorID 触发 .scrollPosition(id:) 自动 scrollTo
            if let anchor = scrollAnchorPhotoID {
                scrollAnchorID = anchor
            }
            hasRestoredInitialScroll = true
        }
        // V6.P1.6: ScrollView viewport 实测 — hot zone 真正按 viewport 边界算
        //   配 masonryFlatLayout 同 .onGeometryChange 链, 0 状态 race (首次 body 同步写)
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { _, newSize in
            scrollViewportHeight = newSize.height
        }
    }

}
