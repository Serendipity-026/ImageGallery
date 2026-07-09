//
//  PhotoGridView+Body.swift
//  ImageGallery
//
//  V6.128.3: 抽 PhotoGridView.bodyContent (var body) 到独立 file
//    跟 V6.119-127 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 / V6.126.3 / V6.127.3 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//
//  关联字段:
//    - @State / @Binding / @Query / @AppStorage 全部在主 file (property wrapper 不可 extension 内 declare)
//    - @ViewBuilder private var navigationTitle / contentView / photoGrid 都在主 file (computed var in extension 允许,
//      但跟 var body 配对, 一起留主 file 语义更清晰, 跟 V6.124 ContentView 范式一致)
//    - masonryRowsView 已在 V6.128.2 抽到 +Masonry.swift, bodyContent 调它
//    - handleTap + applyTapOutcome 已在 V6.128.1 抽到 +Tap.swift, masonryRowsView 透传 handleTap 给 cell
//

import Foundation
import SwiftUI

extension PhotoGridView {
    var bodyContent: some View {
        VStack(spacing: 0) {
            // V4.9.3: 加载中优先于空状态 (导入时 brief Shimmer)
            if isImporting {
                PhotoGridLoadingState(thumbnailSize: thumbnailSize)
                    .transition(.opacity)
            } else if photos.isEmpty && !hasSelection {
                PhotoGridEmptyState(
                    searchText: searchText,
                    folder: folder,
                    tag: tag,
                    filterUnfiled: filterUnfiled,
                    filterDuplicates: filterDuplicates,
                    filterRecent7Days: filterRecent7Days,
                    filterLargeFiles: filterLargeFiles,
                    filterInTrash: filterInTrash,
                    isFilterActive: isFilterActive,
                    onImport: onImport,
                    onClearFilters: onClearFilters,
                    // V6.08: 回收站空状态副提示用 live retentionDays (之前写死 30)
                    retentionDays: retentionDays
                )
                .transition(.opacity)
            } else {
                contentView
                    .transition(.opacity)
            }
        }
        // V6.122 (a11y P0-a): grid 整体 a11y landmark
        //   .contain 保留 child focus (cell 单独朗读, 跟 V6.22.2 PhotoThumbnailView a11y 兼容)
        //   .accessibilityLabel + .accessibilityValue 进 grid 时朗读 1 次
        //   .isHeader trait: VoiceOver 转子元素前先朗读 header, 用户知道当前位置
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yGridLabel)
        .accessibilityValue(Copy.a11yGridPhotoCount(photos.count))
        .accessibilityAddTraits(.isHeader)
        // V3.6.39: 触发视图模式切换的 transition 动画
        .animation(Animations.medium, value: viewMode)
        // V3.6.43: 触发空状态切换的 transition 动画
        .animation(Animations.medium, value: photos.isEmpty && !hasSelection)
        // V4.9.3: 触发 loading 状态切换的 transition 动画
        .animation(Animations.quick, value: isImporting)
        .navigationTitle(navigationTitle)
        .onAppear {
            Self.syncGridCache(model: model, allPhotos: allPhotos, folders: folders, allTags: allTags)
        }
        // V6.166.19 (P0 fix, 2026-07-06): .task(id: allPhotos.count) 取代 V6.166.18 .onAppear { recomputePhotos() }
        //   V6.166.18 chain (.onAppear 兜底) 根因: 依赖 model.grid.allPhotos 已被 ContentView.body 顶部 push
        //                            (V6.458 init + syncGridCache + post notification 4 重保险) — 时序 race
        //   V6.166.19 修法: .task 用 own @Query allPhotos.count 作 id — SwiftUI/SwiftData 保证 @Query fetch 完成
        //                    (count > 0) 时 task 才 fire, 此时 own allPhotos 已是非空数组.
        //                    recomputePhotos() 内部 source 现在也用 own allPhotos (跟 V6.166.19 配套),
        //                    0 race condition, "打开软件不显示缩略图" 真根因消除.
        //   性能: .task(id:) id 变化时才 cancel + restart — count 稳定后续不重启 (0 开销).
        .task(id: allPhotos.count) {
            // guard 防 count=0 时跑 (首次 mount, fetch 未完成)
            guard !allPhotos.isEmpty else { return }
            scheduleGridRefresh(debounceNanoseconds: 0)
        }
        // V6.95.50 (P1-A 修): view 销毁时停 autoScrollTask
        //   @State 持有 task 不会阻止 view 销毁, 但 task 持续跑浪费 CPU
        //   onDisappear 显式 cancel → 干净退出
        .onDisappear {
            stopAutoScroll()
            cancelGridRefresh()
        }
        // V6.452 (bug fix, 2026-07-06): PhotoGridView 监听自己 @Query allPhotos 变化
        //   之前只依赖 ContentView 发 .gridModelDidChange notification 触发 recomputePhotos
        //   根因: SwiftData @Query 在 PhotoGridView body 求值后异步 fetch, 完成后触发 @Query invalidation
        //         ContentView 也持 @Query allPhotos, 在它 .onChange(of: allPhotos) 里发 .gridModelDidChange
        //         但 PhotoGridView 注册 .onReceive(publisher) 可能在 ContentView 已经 post notification 之后
        //         → PhotoGridView 永远收不到启动后的第一次 .gridModelDidChange
        //         → 保持 photos=[] 显示空状态, 即使 sidebar 已显示正确数量 (model.grid.allPhotos 已被 ContentView 推)
        //   修法: PhotoGridView 自己监听 @Query allPhotos 变化 (自己是 @Query 持有者, invalidation 时机最准)
        //         .onChange(of: allPhotos) 触发时, 说明 @Query 已 fetch 完成, model.grid.allPhotos 也已被 syncGridCache 推过
        //         立即跑 recomputePhotos() 同步算 photos
        //   风险: 跟 ContentView 推 model.grid.allPhotos 同步, 避免双重 fetch
        //         syncGridCache 已用 count 比较防重复赋值, 0 开销
        .onChange(of: allPhotos) { _, _ in
            Self.syncGridCache(model: model, allPhotos: allPhotos, folders: folders, allTags: allTags)
            scheduleGridRefresh()
        }
        .onChange(of: folders) { _, _ in
            Self.syncGridCache(model: model, allPhotos: allPhotos, folders: folders, allTags: allTags)
        }
        .onChange(of: allTags) { _, _ in
            Self.syncGridCache(model: model, allPhotos: allPhotos, folders: folders, allTags: allTags)
        }
        // V3.6.5: filterSignature 变化时 (任一 filter input) 触发重算 + 通知父视图
        .onChange(of: filterSignature) { _, _ in
            scheduleGridRefresh()
        }
        // V5.39.7: 拖拽重排后触发重算
        //   masonryRowsView 内部 onReorder 闭包会增 reorderRefreshTrigger
        //   → 此 .onChange 触发 → recomputePhotos 重 fetch + 重排 (新 sortOrder 生效)
        .onChange(of: reorderRefreshTrigger) { _, _ in
            scheduleGridRefresh()
        }
        // 监听 GridViewModel 数据变更 (删除/移动/评分等) → 立即刷新 visible photos
        .onReceive(NotificationCenter.default.publisher(for: .gridModelDidChange)) { _ in
            scheduleGridRefresh()
        }
        // V6.458: 删 V6.456 .task(id:) — initialPhotos 已在 init 同步算好, 不需要异步兜底
        //   V6.458 init 同步从 model.grid.allPhotos + 当前 filters 算 initialPhotos (3033 in selection=.all)
        //   首帧 bodyContent 读 photos 已是 3033, 直接 grid, 0 帧闪烁
        //   后续 import/delete 仍走 .onChange(of: allPhotos) + .onReceive(.gridModelDidChange) 兜底 (同 pattern)
    }

    private var navigationTitle: String {
        let trimmed = searchText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return Copy.gridTitleSearch(trimmed) }
        if let folder = folder { return folder.name }
        if let tag = tag { return "#\(tag.name)" }
        // V5.8: 砍"收藏"——侧边栏无收藏入口
        if filterUnfiled { return Copy.sidebarUnfiled }
        if filterDuplicates { return Copy.sidebarDuplicates }
        if filterRecent7Days { return Copy.gridTitleRecent7Days }
        if filterLargeFiles { return Copy.gridTitleLargeFiles }
        if filterInTrash { return "回收站" }  // V4.36.x: 统一为"回收站"
        return Copy.sidebarAll
    }

    // ─── 根据视图模式切换 ───
    // V3.6.39: 加 .transition(.opacity) + .animation 让模式切换平滑
    // V5.28: 删 V5.23 top fade gradient (误判为 Photos 风格)
    //   - 之前我以为 Photos.app Library 顶部有 fade, 实际无
    //   - Photos 实际: grid 顶 cell 与 toolbar 硬接
    @ViewBuilder
    private var contentView: some View {
        switch viewMode {
        case .grid:
            photoGrid
                // V5.25: 平滑密度切换动画——spring animation 在 thumbnailSize 变化时
                //   spring response 0.3 + damping 0.8: 快速但不"弹"
                .animation(Animations.interactive, value: thumbnailSize)
                .transition(.opacity)
        case .list:
            PhotoListView(
                photos: photos,
                selection: selection,
                searchText: searchText,
                onTap: handleTap,
                onDoubleTap: onDoubleTap
            )
            .transition(.opacity)
        case .timeline:
            PhotoTimelineView(
                photos: photos,
                selection: selection,
                onTap: handleTap,
                onDoubleTap: onDoubleTap
            )
            .transition(.opacity)
        // V6.204: @unknown default 兜底 — 未来 ViewMode 加新 case 走 .grid (Photos.app 默认模式)
        @unknown default: photoGrid
        }
    }

    // ─── 图片网格 ───
    // Fixed-column photo grid：每行数量稳定，图片内容在 cell 内保持比例。
    // V5.29: 接入 GridLayout.computeRows (model 层纯函数)
    // V5.39.2: grid 左右侧栏间距——避免 thumbnails 贴 sidebar/status bar
    //   之前 V5.28 edge-to-edge (无 padding)——cell 直接顶到侧栏边缘
    //   用户反馈"缩略图和左右侧栏距离太近, 视觉压迫"
    // V6.169.19: gridHorizontalPadding 搬主 file (Swift 禁止 extension stored property, V6.169.18 漏扫常量)
    //   16pt 横向 padding: cell 距侧栏 16pt 留白, 视觉舒适

    @ViewBuilder
    var photoGrid: some View {
        GeometryReader { geo in
            // V5.39.2: 减 2 × gridHorizontalPadding——cell 算的 availableWidth 是 padded area
            //   配合下面 masonryFlatLayout / masonryDateGroupedLayout 的 .padding(.horizontal, ...)
            //   让 cell 视觉上落在缩进后的容器内, 不溢出
            let availableWidth = geo.size.width - 2 * gridHorizontalPadding
            let rowHeight: CGFloat = thumbnailSize  // 缩略图大小 = 行高
            // V5.19: rowSpacing 8pt → 16pt, cellSpacing 12pt → 20pt
            // V5.27: 20pt → 8pt, 16pt → 8pt——macOS Photos Library 节奏
            // V5.28: 8pt → 4pt——更紧凑的 Photos.app 实际 (2-3pt 太紧, 4pt 折衷)
            // V5.37: 4pt → 8pt——User 反馈'行与行之间没有间距'
            // V5.39.2: 8pt → 6pt——均匀网格间距, Photos.app / Lightroom 4-6pt 节奏
            // V6.305 (P0 大重构 — Settings 5 categories 步骤 7): cellSpacing/rowSpacing 改 settings 驱动
            //   之前 hardcoded `let cellSpacing = 4` 没法让用户调, V6.299 加 thumbnailSpacing 字段后接线
            //   rowSpacing 跟 cellSpacing 同步 — 用户调缩略图间距, 横向纵向网格节奏保持一致
            //   设置范围 2-16pt (V6.301 ThumbnailSettingsView 约束)
            let cellSpacing: CGFloat = CGFloat(settings.thumbnailSpacing)
            let rowSpacing: CGFloat = cellSpacing

            // V6.17.0: 算 cell frames — 给矩形圈选 hit test 用
            //   用同一套 layout params (cellSize/cellSpacing/rowSpacing/padding)
            //   跟下方 masonryRowsView 计算完全一致, frame 位置精准
            let cellFrames = computeCellFrames(
                availableWidth: availableWidth,
                rowHeight: rowHeight,
                rowSpacing: rowSpacing,
                cellSpacing: cellSpacing,
                gridPadding: gridHorizontalPadding
            )

            // V4.37.1: 条件分支——isDateBased 时按日期分组, 否则平铺
            Group {
                if sortOption.isDateBased {
                    masonryDateGroupedLayout(
                        availableWidth: availableWidth,
                        gridHorizontalPadding: gridHorizontalPadding,
                        rowHeight: rowHeight,
                        rowSpacing: rowSpacing,
                        cellSpacing: cellSpacing,
                        // V6.17.0.3: cell frames 透传到 masonry 内挂 gesture + overlay
                        cellFrames: cellFrames
                    )
                } else {
                    masonryFlatLayout(
                        availableWidth: availableWidth,
                        gridHorizontalPadding: gridHorizontalPadding,
                        rowHeight: rowHeight,
                        rowSpacing: rowSpacing,
                        cellSpacing: cellSpacing,
                        // V6.17.0.3: cell frames 透传到 masonry 内挂 gesture + overlay
                        cellFrames: cellFrames
                    )
                }
            }
            // V6.17.0: 矩形圈选 gesture 挂 photoGrid 根 — 跟 cell frames 同坐标系
            //   用 .local (GeometryReader 内), 跟 cellFrames 完全对齐
            //   V6.17.0.3: gesture + overlay 都搬进 masonryFlatLayout/masonryDateGroupedLayout
            //     内的 VStack — 之前挂 Group 跟 cell frames 不同 space (Group 是 GeometryReader
            //     空间, VStack 是 photoGrid named space), rect 跟 overlay 不同步 → 视觉滞后
            //     而且 gesture 触发时 sidebar 的 List(selection:) 也并行识别 (simultaneousGesture
            //     不挡), 拖到 sidebar 区域时 sidebar 选中被改 — "影响侧边栏" BUG
            //   现在 gesture + overlay 都在 VStack 上 (photoGrid space + VStack bounds):
            //     - rect 跟 cell frames 完全同 space → 视觉精准
            //     - gesture 限定在 VStack bounds 内 → 不会跟 sidebar 串扰
        }
    }
}
