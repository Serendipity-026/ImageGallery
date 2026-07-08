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
//      / filterState / selectionEmpty / selectionSingle / importProgress
//      / recentSearches — MainLayoutView 透传
//    - allFolders / allTags (主 file @Query) — MainLayoutView 透传
//

import Foundation
import AppKit
import SwiftUI

extension ContentView {
    // MARK: - 主布局 (V3.5.17 mainLayout + V4.10.0 pathBarPane)

    // 主布局（V3.5.17：拆到 Views/Layout/MainLayoutView.swift；V4.0.0 toolbar 迁出到 native .toolbar；V4.8.0 改为 NSToolbar；V6.105: Views/ 子目录化）
    // V4.10.0: 把 3 个区块抽到 private var pane（sidebarPane/gridPane/detailPane）
    //   避免 mainLayout body 内 100+ 行的 PhotoGridPane 闭包列表触发 type-check 超时
    var mainLayout: some View {
        // V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: MainLayoutView 不再需要沉浸态相关入参
        //   V6.13 起点: pathBar + split + showSidebar + undoManager + toast + storage error
        //   V6.448: 加 immersivePhoto/Index + 6 callbacks (immersive 接 PhotoDetailView 到 overlay)
        //   V6.459.3 折中: 加 immersiveSidebar 闭包 + sidebarColumnWidth (@AppStorage 内部)
        //   V6.459.4 现在: 全部沉浸态相关入参回滚 — PhotoDetailView 迁到 NavigationSplitView detail column
        //                   (ContentView+MainSplitPane.swift ImmersivePhotoStackWrapper 接管)
        //                   MainLayoutView 职责: pathBar + split + toast + storage error overlay
        //   范式: 单一视图树 — sidebar/content/detail 都在 NavigationSplitView 里, 不需 overlay 跨界桥
        //   Photos 真版一致: sidebar 显隐由 @AppStorage 决定持续生效, 大图查看器占用 detail column 区域
        MainLayoutView(
            pathBar: { pathBarPane },
            split: { mainSplitPane },
            showSidebar: Bindable(model.settings).showSidebar,
            undoManager: model.undoManager,
            toastQueue: model.toastQueue,
            // V6.459.4: 删 7 个沉浸态入参 (immersivePhoto/Index/visiblePhotos/6 callbacks)
            //   全部 caller 改走 ContentView+MainSplitPane.swift ImmersivePhotoStackWrapper
            // V6.21.1 (Phase 1.2): toast close button → 用户主动 dismiss
            //   调 model.scheduleDismissToast() 移除队首 + 触发 next toast 显示
            onToastDismiss: { model.scheduleDismissToast() },
            // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner 三件套
            //   onAppear 已调 model.checkStorage() 写入 storageErrorMessage
            //   retry 重新检测, dismiss 主动清空 (用户确认后不再提示)
            storageError: model.storageErrorMessage,
            onRetryStorage: { model.checkStorage() },
            onDismissStorageError: { model.storageErrorMessage = nil }
        )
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
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 12)

                contentSearchField
                    .frame(width: 320)
                    .padding(.trailing, 16)
            }
            .padding(.vertical, 6)
            .background(Color(nsColor: .windowBackgroundColor))

            // V4.36.x: 工具栏筛选按钮激活时显示 chip 行
            //   仅 filterState.isActive 时返回 ActiveFiltersBar（内部 EmptyView 早返）
            //   V3.5.17 PathBar 已被本组件"复活"——新的筛选状态可视化
            ActiveFiltersBar(
                filterState: bindableModel.filterState,
                allFolders: folders,
                allTags: allTags
            )
        }
    }

    private var contentSearchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.secondary)

            TextField(Copy.searchPlaceholder, text: Bindable(model.grid).searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .onSubmit {
                    model.grid.recordRecentSearch(model.grid.searchText)
                }

            if !model.grid.searchText.isEmpty {
                Button {
                    model.grid.searchText = ""
                } label: {
                    Image(systemName: IconNames.xmarkCircleFill)
                        .font(.system(size: 12, weight: .regular))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Copy.clearRecentSearches)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color(nsColor: .separatorColor).opacity(0.35), lineWidth: 0.5)
        )
        .help(Copy.searchHelpSyntax)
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
