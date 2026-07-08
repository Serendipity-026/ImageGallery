//
//  ContentView+GridPane.swift
//  ImageGallery
//
//  V6.135.2: 抽 gridPane (V3.5.17 起点, V4.10.0 抽 pane, V4.36.6 switch viewMode → 3 视图,
//    V6.31.1 加 transition crossfade + scale, V6.71 取消 ContextualSelectionBar) 到独立 file
//    跟 V6.135.1 mainSplitPane 范式平行 — extension 跨 file 抽 @ViewBuilder computed var pane
//    0 业务改动, 1 var 抽走 (主 file 倒数第二大段, 140 行 + 6 行注释)
//
//  关联字段:
//    - model.viewMode (ContentViewModel) — switch 触发 transition
//    - model.grid (GridViewModel) — selection / searchText / filter 注入 PhotoGridPane
//    - model.filterState / model.settings (ContentViewModel) — filter / retentionDays 透传
//    - model.layoutMode (ContentViewModel) — masonry 模式透传 PhotoGridView
//    - bindableGrid (主 file) — bindableModel.grid.* 注入
//    - PhotoGridPane (Views/Grid/PhotoGridPane.swift) — grid 视图
//    - PhotoListView (Views/Common/ViewModeList.swift) — list 视图
//    - PhotoTimelineView (Views/Common/ViewModeTimeline.swift) — timeline 视图
//    - onPhotoDoubleTap (主 file) — PhotoListView / PhotoTimelineView tap
//

import Foundation
import SwiftUI

extension ContentView {
    // V4.36.6: 中间列根据 viewMode 切换 3 视图
    //   旧版 gridPane 只返回 PhotoGridPane, viewMode 在 popover 切换无效
    //   新版 switch viewMode → 3 个 Pane 之一, 都用 visiblePhotos (PhotoStats.filtered)
    //   共享 filter helper 保证 3 视图显示完全一致的内容
    // V6.31.1: 加 transition modifier — view mode 切换 crossfade + scale 0.95→1 (Photos.app 范式)
    //   配合 .animation(value: viewMode) 让 transition 真触发
    @ViewBuilder
    var gridPane: some View {
        // V6.31.1: 包 Group → switch 多 view 转 single view, 上面 .transition / .animation 修饰才能作用
        // V6.71 (取消 ContextualSelectionBar): 删 gridPane 顶部 VStack + 44pt contextual bar
        //   之前: 选中时 grid 顶部滑出 44pt contextual bar (Tag/Move/Rename/Export/Delete)
        //   现在: 主 toolbar move/export/delete items 在 selected 时 enable (V6.66 已加)
        //         Tag 通过右键 cell submenu 触发 (V6.29.3 已加 manageTags)
        //         StatusBar 强化显示 "已选 N 张" (V6.71) — Photos 真版底栏对齐
        //   视觉: 选中 0→1 无 layout shift (grid 不下移), 内容区变大 ~7%
        Group {
            switch model.viewMode {
            case .grid:
                PhotoGridPane(
                    // V6.409: 新增 model init param, 转发给 PhotoGridView (改用 SwiftData @Query cache)
                    model: model,
                    // V6.28: selection 在 grid
                    // V6.28: selection 在 grid
                    selection: bindableGrid.selection,
                    folder: model.grid.currentFolder,
                    tag: model.grid.currentTag,
                    searchText: model.grid.searchText,
                    // V5.8: 砍 filterFavorites
                    filterUnfiled: model.grid.filterUnfiled,
                    filterDuplicates: model.grid.filterDuplicates,
                    filterRecent7Days: model.grid.filterRecent7Days,
                    filterLargeFiles: model.grid.filterLargeFiles,
                    filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                retentionDays: model.settings.trashRetentionDays,
                thumbnailSize: model.grid.thumbnailSize,
                // V5.17: 缩略图布局模式 3 选项（方格 / 按比例 / 按比例满行）
                //   透传到 PhotoGridView.masonryRowsView 决定 uniformWidth/stretchLastRow
                layoutMode: model.layoutMode,
                sortOption: model.grid.sortOption,
                // V6.305 (P0 大重构 — Settings 5 categories 步骤 7): settings 透传
                //   cellSpacing/rowSpacing 走 settings.thumbnailSpacing 驱动
                settings: model.settings,
                // V5.60-6 启动恢复 + V5.61-1 auto-save——PhotoGridView 双向读写 model
                scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                // V4.36.6: visiblePhotos 改 computed property, 此 callback 不再需要
                //   保留参数避免破坏 PhotoGridPane 签名——传 noop
                // V6.95.53 (V-7 P2 perf 2): 不再 noop — 加增量预热
                //   4 处 hook (onAppear / filterChange / reorderChange / gridModelDidChange) 都触发
                //   重复调 0 浪费: warmup 内部查 ThumbnailCache, 命中立即返回
                //   取 visible 前 50 张 (跟启动 warmup 一致, 大库不爆内存)
                //   .background priority 不抢主线程
                onVisiblePhotosChange: { photos in
                    Task(priority: .background) {
                        let urls = Array(photos.prefix(50)).map { $0.fileURL }
                        guard !urls.isEmpty else { return }
                        // V6.314: visible warmup 走 settings.thumbnailCacheQuality 驱动
                        //   1.5x quality.pixelSize (跟 cell initial 范式一致)
                        let cacheQuality = ThumbnailCacheQuality(rawValue: model.settings.thumbnailCacheQuality) ?? .medium
                        let warmupMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 1.5
                        await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: warmupMaxPixelSize)
                    }
                },
                onImport: { model.importVM.startImport() },
                onBatchDelete: { model.grid.showingBatchDeleteConfirm = true },
                onClearMultiSelect: { model.grid.selection = .empty },
                // V6.22.1 (P2 #2): 旋转回调 — cell → pane → grid view 透传, 最终调 model.grid.rotateSelected
                //   单 cell 右键 rotate (cell menu) — ContentView 先把 selection 设成单选这张图, 再 rotate
                onRotate: { photo, clockwise in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.rotateSelected(clockwise: clockwise)
                },
                onMarkup: {
                    model.grid.showingMarkupSheet = true
                },
                onDoubleTap: { handlePhotoDoubleTap($0) },
                onShowInfo: { photo in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.enterImmersive(photo)
                    DispatchQueue.main.async {
                        photoDetailCommands.openInspector += 1
                    }
                },
                onDelete: { photo in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.handleDelete()
                },
                onClearFilters: { model.grid.resetFilters() },
                onExportComplete: { count in
                    model.showToast(Copy.exported(count), type: .success)
                },
                // V5.39.7: 重排回调——no-op (PhotoGridView 内部 @State trigger 已处理刷新)
                //   透传 onReorder 闭包到 cell → 调时增 reorderRefreshTrigger → .onChange → recomputePhotos
                //   ContentView 不需要做事, 闭包仅用于保持 chain 类型一致
                onReorder: {},
                // V5.61-1: .scrollPosition(id:) onChange 写回 model.grid (UserDefaults 持久化)
                onScrollAnchorChange: { newID in model.grid.scrollAnchorPhotoID = newID },
                // V6.17.0: 矩形圈选 state 透传到 PhotoGridView (跟 init 参数顺序对齐)
                //   PhotoGridView 内部 photoGrid 的 GeometryReader 算 cell frames,
                //   gesture 挂 photoGrid, 跟 cell frames 同坐标系
                isMarqueeActive: isMarqueeActiveBinding,
                marqueeRect: marqueeRectBinding,
                marqueeCursorPoint: marqueeCursorPointBinding
            )
        case .list:
            // V5.60-3: 合并 PhotoListPane + PhotoTimelinePane → PhotoListOrTimelinePane
            //   1 个 Pane + kind 路由替代 2 个 Pane——节省 88 行
            // V6.28: grid 业务走 model.grid
            PhotoListOrTimelinePane(
                selection: bindableGrid.selection,
                folder: model.grid.currentFolder,
                tag: model.grid.currentTag,
                searchText: model.grid.searchText,
                // V5.8: 砍 filterFavorites
                filterUnfiled: model.grid.filterUnfiled,
                filterDuplicates: model.grid.filterDuplicates,
                filterRecent7Days: model.grid.filterRecent7Days,
                filterLargeFiles: model.grid.filterLargeFiles,
                filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维（签名一致；本视图不实际用）
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                sortOption: model.grid.sortOption,
                photos: model.grid.visiblePhotos,
                kind: .list,
                onTap: { model.grid.handleTap($0) },
                onDoubleTap: { handlePhotoDoubleTap($0) }
            )
        case .timeline:
            PhotoListOrTimelinePane(
                selection: bindableGrid.selection,
                folder: model.grid.currentFolder,
                tag: model.grid.currentTag,
                searchText: model.grid.searchText,
                // V5.8: 砍 filterFavorites
                filterUnfiled: model.grid.filterUnfiled,
                filterDuplicates: model.grid.filterDuplicates,
                filterRecent7Days: model.grid.filterRecent7Days,
                filterLargeFiles: model.grid.filterLargeFiles,
                filterInTrash: model.grid.filterInTrash,
                // V4.36.x: 工具栏筛选 4 维（签名一致；本视图不实际用）
                selectedFolderIDs: model.filterState.folders,
                selectedTagIDs: model.filterState.tags,
                selectedShapes: model.filterState.shapes,
                filterMinRating: model.filterState.minRating,
                sortOption: model.grid.sortOption,
                photos: model.grid.visiblePhotos,
                kind: .timeline,
                onTap: { model.grid.handleTap($0) },
                onDoubleTap: { handlePhotoDoubleTap($0) }
            )
            // V6.205: @unknown default 兜底 — 未来 ViewMode 加新 case 走 .grid (Photos.app 默认模式, 跟 V6.204 范式)
            @unknown default:
                // 兜底用 .grid 模式 — 跟 V6.204 PhotoGridView+Body 范式一致
                EmptyView()  // 兜底返回空视图, 实际场景不会出现 (ViewMode 3 case 已 exhaustive)
            }
        }
        // V6.31.1: view mode 切换过渡 — crossfade + scale 0.95→1 (Photos.app 范式)
        //   .transition 只在 view 出现/消失时触发, 配合 .animation(value: viewMode) 让 SwiftUI 跑 transition
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .animation(Animations.standard, value: model.viewMode)
    }
}
