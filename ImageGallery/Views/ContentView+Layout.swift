//
//  ContentView+Layout.swift
//  ImageGallery
//
//  V6.135.1: 抽 mainSplitPane → ContentView+MainSplitPane.swift (主 file 最大段)
//    0 业务改动, ContentView 主入口 (bodyContent) 0 改
//    跟 V6.124.2 (+Layout) 范式平行 — extension 跨 file 抽 computed var pane
//    跨 file extension 共享 ContentView private 成员 (instance member, 同 access level), 0 access 调整
//
//  关联字段:
//    - MainLayoutView / SidebarView (Views/Layout/, Views/Sidebar/)
//    - model.settings / model.grid / model.importVM / model.undoManager / model.filterState
//    - ContentView+MainSplitPane.swift — mainSplitPane (V6.135.1 抽走)
//    - @Binding isDropTargeted / isBoxSelecting / searchText / sortOption / viewMode / thumbnailSize
//      / filterState / selectionEmpty / selectionSingle / canGoBack / canGoForward / importProgress
//      / recentSearches — MainLayoutView 透传
//    - allFolders / allTags (主 file @Query) — MainLayoutView 透传
//

//
//  关联字段 (主 file + extension):
//    - MainLayoutView / MainSplitView / SidebarView / PhotoGridView / PhotoListView / PhotoTimelineView
//      (Views/Layout/, Views/Grid/, Views/Sidebar/)
//    - model.settings (ContentViewModel back-ref)
//    - model.grid (GridViewModel)
//    - model.importVM (ImportViewModel)
//    - model.undoManager / model.filterState (ContentViewModel)
//    - ToolbarActions (MainSplitToolbar.swift:163)
//    - ActiveFiltersBar (Views/Grid/ActiveFiltersBar.swift)
//    - Animations.standard (Utility)
//    - isDropTargeted / isBoxSelecting (主 file @State)
//    - handlePhotoDoubleTap (主 file func, V6.96.43.1 抽)
//

import Foundation
import SwiftUI

extension ContentView {
    // MARK: - 主布局 (V3.5.17 mainLayout + V4.10.0 pathBarPane)

    // 主布局（V3.5.17：拆到 Views/Layout/MainLayoutView.swift；V4.0.0 toolbar 迁出到 native .toolbar；V4.8.0 改为 NSToolbar；V6.105: Views/ 子目录化）
    // V4.10.0: 把 3 个区块抽到 private var pane（sidebarPane/gridPane/detailPane）
    //   避免 mainLayout body 内 100+ 行的 PhotoGridPane 闭包列表触发 type-check 超时
    var mainLayout: some View {
        MainLayoutView(
            pathBar: { pathBarPane },
            split: { mainSplitPane },
            showSidebar: Bindable(model.settings).showSidebar,
            undoManager: model.undoManager,
            toastQueue: model.toastQueue,
            immersivePhoto: Bindable(model.grid).immersivePhoto,
            immersiveIndex: Bindable(model.grid).immersiveIndex,
            visiblePhotos: model.grid.visiblePhotos,
            onImmersiveDismiss: { model.grid.immersivePhoto = nil },
            // V6.21.1 (Phase 1.2): toast close button → 用户主动 dismiss
            //   调 model.scheduleDismissToast() 移除队首 + 触发 next toast 显示
            onToastDismiss: { model.scheduleDismissToast() },
            // V6.95.1: 详情列回调 (immersive 内删除 / 错误信息) — 见下 immersiveDelete / immersiveError
            onImmersiveDelete: { photo in model.immersiveDelete(photo: photo) },
            onImmersiveError: { msg in model.showToast(msg, type: .error) },
            // V6.96.15 (P1-3): 沉浸式 f/1-5/d/0 快捷键回调
            //   onImmersiveFavorite: toggle 当前 photo 收藏 (rating 0 ↔ 5)
            //   onImmersiveRating: 直接设 rating (0-5, 0 = 清除)
            //   走 model.grid.batchSetRating 跟 V6.22.1 cell 右键 rating 同一 source
            onImmersiveFavorite: { photo in
                let target: Int = photo.isFavoriteComputed ? 0 : 5
                model.grid.batchSetRating(target)
            },
            onImmersiveRating: { photo, rating in
                model.grid.batchSetRating(rating)
            },
            // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner 三件套
            //   onAppear 已调 model.checkStorage() 写入 storageErrorMessage
            //   retry 重新检测, dismiss 主动清空 (用户确认后不再提示)
            storageError: model.storageErrorMessage,
            onRetryStorage: { model.checkStorage() },
            onDismissStorageError: { model.storageErrorMessage = nil }
        )
        // V6.74.6: 删 .onChange(of: isBoxSelecting) marquee hint dismiss 逻辑 — hint 整撤掉
    }

    // V3.5.17：PathBar 已禁用（用户偏好）
    // 保留 MainLayoutView 接口；空 @ViewBuilder 闭包 = EmptyView = 不占空间
    // 如要恢复：取消下面注释即可
    //
    // if !pathSegments.isEmpty {
    //     PathBar(
    //         segments: pathSegments,
    //         onNavigate: { target in
    @ViewBuilder
    var pathBarPane: some View {
        // V4.36.x: 工具栏筛选按钮激活时显示 chip 行
        //   仅 filterState.isActive 时返回 ActiveFiltersBar（内部 EmptyView 早返）
        //   V3.5.17 PathBar 已被本组件"复活"——新的筛选状态可视化
        ActiveFiltersBar(
            filterState: bindableModel.filterState,
            allFolders: folders,
            allTags: allTags
        )
    }

    // MARK: - 3 pane (V4.10.0 mainSplitPane + sidebarPane + gridPane)


    var sidebarPane: some View {
        SidebarView(
            selection: bindableModel.sidebarSelection,
            photoSelection: bindableGrid.selection,
            // V4.0.0.6: 缩放 + 排序搬到侧栏顶部（"视图控制中心"）
            // V6.28: thumbnailSize/sortOption 在 grid
            thumbnailSize: bindableGrid.thumbnailSize,
            sortOption: bindableGrid.sortOption,
            // P4.1.1: 注入 model 让 sidebar 触发 smart folder 创建 sheet
            model: model,
            // V6.10: 注入 undoManager 让拖到 folder 注册 undo (跟 batchMove 模式一致)
            undoManager: model.undoManager
            // V4.1.0f: 移除 showSidebar binding（hide 按钮完全搬回主工具栏）
        )
    }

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
                        await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: 600)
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
                // V6.94.1 (P0 #3): 标注回调 — 走 NotificationCenter.markupRequested (跟 Edit menu ⌘M 同源)
                //   ContentView 在 .onReceive 监听 → model.grid.showingMarkupSheet = true
                //   MarkupSheet 弹 → 选中 1 张图时启用 (resolvedSingle), 0/多张图走 toast 提示
                onMarkup: {
                    NotificationCenter.default.post(name: .markupRequested, object: nil)
                },
                onDoubleTap: { handlePhotoDoubleTap($0) },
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
            }
        }
        // V6.31.1: view mode 切换过渡 — crossfade + scale 0.95→1 (Photos.app 范式)
        //   .transition 只在 view 出现/消失时触发, 配合 .animation(value: viewMode) 让 SwiftUI 跑 transition
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .animation(Animations.standard, value: model.viewMode)
    }
}
