//
//  ContentView+Layout.swift
//  ImageGallery
//
//  V6.135.2: 抽 gridPane → ContentView+GridPane.swift (主 file 倒数第二大段)
//    0 业务改动, ContentView 主入口 (bodyContent) 0 改
//    跟 V6.135.1 mainSplitPane 抽走对仗 — ContentView+Layout 现在剩 2 pane: pathBar/sidebar
//    跨 file extension 共享 ContentView private 成员 (instance member, 同 access level), 0 access 调整
//
//  关联字段:
//    - MainLayoutView / MainSplitView / SidebarView (Views/Layout/, Views/Sidebar/)
//    - model.settings / model.grid / model.importVM / model.undoManager / model.filterState
//    - ContentView+MainSplitPane.swift — mainSplitPane (V6.135.1 抽走)
//    - ContentView+GridPane.swift — gridPane (V6.135.2 抽走)
//    - @Binding isDropTargeted / isBoxSelecting / searchText / sortOption / viewMode / thumbnailSize
//      / filterState / selectionEmpty / selectionSingle / canGoBack / canGoForward / importProgress
//      / recentSearches — MainLayoutView 透传
//    - allFolders / allTags (主 file @Query) — MainLayoutView 透传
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

}
