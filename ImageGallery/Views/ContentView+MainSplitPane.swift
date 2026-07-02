//
//  ContentView+MainSplitPane.swift
//  ImageGallery
//
//  V6.135.1: 抽 mainSplitPane (V3.5.17 起点, V4.10.0 抽 pane, MainSplitView 装配) 到独立 file
//    跟 V6.119-134 范式平行 — extension 跨 file 抽 computed var pane 范式 (跟 V6.130.2 ImmersivePhotoView bodyContent 同 pattern)
//    0 业务改动, 1 var 抽走 (主 file 最大段, 136 行)
//
//  关联字段:
//    - @Binding isDropTargeted / isBoxSelecting (主 file @State) — MainSplitView 接
//    - @Bindable var model (主 file) — bindableModel.gridToolbarActions / bindableModel.selection 注入
//    - MainSplitView (Views/Layout/MainSplitView.swift, V6.126 已拆 12 file) — mainSplitPane 主体
//    - toolbarActions (主 file private property) — MainSplitView 注入
//    - searchText / sortOption / viewMode / thumbnailSize / filterState / selectionEmpty / selectionSingle
//      / canGoBack / canGoForward / importProgress / recentSearches @Binding (主 file) — 透传
//    - allFolders / allTags (主 file @Query) — MainSplitView 透传
//    - onSearchSubmit / onPhotoDoubleTap closure (主 file) — MainSplitView 注入
//    - model.grid.dropOverlay / searchCompletion 调 — 透传给 MainSplitView
//

import Foundation
import SwiftUI

extension ContentView {
    // V3.6.32: 恢复到 V3.6.27 顶层加 .boxSelectionGesture 模式
    // V6.17.0: 矩形圈选 gesture 移到 PhotoGridView 内部 (cell frames 同坐标系)
    //   mainSplitPane 不再挂 gesture, 也不挂 overlay (overlay 还在用 mainSplitPane 旧坐标,
    //   跟 photoGrid 内部 rect 略差; V1 接受, 后续 V2 polish 把 overlay 也搬进去)
    var mainSplitPane: some View {
        // V6.95.1 (Part 6): 删 showDetail 接线 — MainSplitView 已无 Detail 列
        MainSplitView(
            isDropTargeted: $isDropTargeted,
            isBoxSelecting: $isBoxSelecting,
            onDrop: { providers in model.importVM.handleDrop(providers: providers) },
            toolbarActions: ToolbarActions(
                onImport: { model.importVM.startImport() },
                onExport: { model.grid.batchExport() },
                // V6.95.1 part 6 follow-up-10: 删除按钮 immersive-aware
                //   沉浸式期间: 调 model.immersiveDelete(photo: model.grid.immersivePhoto!) — 用 currentPhoto
                //   平时: 调 model.grid.handleDelete() — 走 batch / single delete 逻辑
                onDelete: {
                    if let photo = model.grid.immersivePhoto {
                        model.immersiveDelete(photo: photo)
                    } else {
                        model.grid.handleDelete()
                    }
                },
                onQuickLook: {
                    // V6.95.1 part 6 follow-up-10: 快速查看 immersive-aware — 沉浸式期间已经是 immersive, 重复进入没意义
                    if model.grid.immersivePhoto == nil {
                        model.grid.enterImmersiveFromSelection()
                    }
                },
                onToggleFilter: { model.grid.resetFilters() },
                onToggleSortDirection: { model.toggleSortDirection() },
                // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
                //   onShare: 弹 NSSharingServicePicker — 走 NotificationCenter.post(.shareRequested)
                //     ContentView +Lifecycle 已经在 .onReceive(NotificationCenter .shareRequested) 监听,直接 post 即可
                //   onFavorite: 把选中照片评分设为 5 (Photo.isFavoriteComputed 语义: rating >= 5 = 收藏)
                //     跟 sidebar "喜欢" 段一致 — 评分 5 星自动归入"喜欢"
                //     再次点击 = 把评分回 0 (toggle 行为跟 menu 一致)
                //   onImportCancel: 取消当前 import task (P0-3, Photos 真版进度条 X 取消)
                onShare: { NotificationCenter.default.post(name: .shareRequested, object: nil) },
                onFavorite: {
                    // Toggle: 当前选中如果有未收藏的 → 全部设为 5;否则全部设为 0
                    let photos = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos)
                    let allFavorited = !photos.isEmpty && photos.allSatisfy { $0.isFavoriteComputed }
                    model.grid.batchSetRating(allFavorited ? 0 : 5)
                },
                onImportCancel: { model.importVM.cancelImport() },
                // V6.96.15 (P0-3): moreMenuSection 3 callback — 走 model.grid.rotateSelected
                //   rotateSelected 已存在 (V6.22.1 P2 #2), 复用
                //   toolbar ... 菜单: 已有 selection,直接 rotate 整 selection
                //   reveal in finder: NSWorkspace.activateFileViewerSelecting — 跟 V6.95.35 沉浸式 Finder button 同源
                onRotateLeft: { model.grid.rotateSelected(clockwise: false) },
                onRotateRight: { model.grid.rotateSelected(clockwise: true) },
                onRevealInFinder: {
                    let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map { $0.fileURL }
                    if !urls.isEmpty {
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                    }
                },
                // V6.96.15 (P0-3) + mainlayoutview hotfix (本 commit): 标注 callback
                //   onMarkup: post .markupRequested notification → ContentView +Lifecycle .onReceive 监听
                //     → model.grid.showingMarkupSheet = true → MarkupSheet 弹
                //   跟 V6.94.1 Edit menu ⌘M 同源 — 单 source of truth 走 notification 桥
                onMarkup: { NotificationCenter.default.post(name: .markupRequested, object: nil) },
                // V6.96.17 (P0-2): back/forward navigation callbacks
                //   onBack: 调 model.goBack() — 弹 backStack, 推当前到 forwardStack
                //   onForward: 调 model.goForward() — 弹 forwardStack, 推当前到 backStack
                //   goBack/goForward 内部不动 sidebarSelection 之外的 state
                onBack: { model.goBack() },
                onForward: { model.goForward() }
                // V6.74.5: 删 onToggleDetail 注入 — ⓘ 按钮从 toolbar 撤掉, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
            ),
            // V6.95.16.8-9: 删 floatingToolbar 调用 (init 参数 + ContentView 调用)
            //   MainSplitView.floatingToolbar 用默认 false (改 @AppStorage 内部读)
            searchText: Bindable(model.grid).searchText,
            sortOption: bindableGrid.sortOption,
            viewMode: Bindable(model).viewMode,
            // V6.79: toolbar slider 绑 settings.thumbnailSize (持久化)
            //   let settings: UserSettings 不是 @Bindable, 不能 $settings.thumbnailSize, 手动 Binding
            //   SettingsView slider 已删 (V6.79.2), toolbar 唯一入口
            thumbnailSize: Binding(
                get: { settings.thumbnailSize },
                set: { settings.thumbnailSize = $0 }
            ),
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            // V6.95.1 part 6 follow-up-10: 沉浸式期间 toolbar 删除按钮改为可用
            //   之前 follow-up-8 强制 selectionEmpty=true 让按钮变灰 — 用户希望 immersive 期间删除按钮可用
            //   修复: selectionEmpty / selectionSingle 改回原行为 (只读 grid.selection, 不在 immersive 期间强制禁用)
            //   删除按钮在 immersive 期间可用, 触发 onDelete 走 immersiveDelete(currentPhoto) — 详见 toolbarActions.onDelete
            selectionEmpty: Binding(
                get: { model.grid.selection.selectedIDs.isEmpty },
                set: { _ in }
            ),
            selectionSingle: Binding(
                get: { model.grid.selection.selectedIDs.count == 1 },
                set: { _ in }
            ),
            // V6.96.17 (P0-2): navigation history canGoBack/canGoForward — toolbar back/forward button 的 disabled 状态
            //   之前 V6.96.17 (P0-2) 加 init params + struct 字段, 但 ContentView 调用方漏注入
            //   Xcode 16 编译报 "Extra arguments at positions #11, #12, #13 in call" (MainSplitView.swift:345)
            //   修: 加 canGoBack / canGoForward binding — 读 model.backStack.isEmpty / forwardStack.isEmpty
            canGoBack: Binding(
                get: { !model.backStack.isEmpty },
                set: { _ in }
            ),
            canGoForward: Binding(
                get: { !model.forwardStack.isEmpty },
                set: { _ in }
            ),
            // V6.95.51 (P3 修): 用 ImportProgress.fraction 真源, 替 ContentView 外重复算
            //   之前: Double(p.current) / Double(max(p.total, 1)) — 跟 fraction 行为等价 (total=0 都返 0)
            //   但: 业务逻辑应在 ImportProgress 内部封装, ContentView 不该知道 current/total 字段
            //   修: fraction 是 ImportProgress 真源, 调用方读 .fraction 即可
            //   删 1 行重复代码, 改 1 行 .fraction 调用
            importProgress: Binding(get: {
                model.importVM.importProgress?.fraction ?? 0.0
            }, set: { _ in }),
            recentSearches: Binding(get: { model.grid.recentSearches }, set: { model.grid.recentSearches = $0 }),
            // V6.74.4: 搜索提交时记录最近搜索 — Photos 范式 (回车 / 失焦)
            onSearchSubmit: { model.grid.recordRecentSearch($0) },
            allFolders: folders,
            allTags: allTags,
            // V6.95.16.8: 删 floatingToolbar 调用 — MainSplitView 用默认 false
            //   原因: V6.95.12 加 floatingToolbar 参数后, ContentView 调用一直 build 错
            //     (V6.95.16.2/.3/.4/.5/.6/.7 连续 6 个 hotfix 都修不好)
            //   swift 编译器在 generic struct init 上对 @ViewBuilder 闭包命名调用有特殊处理
            //   方案: 删 floatingToolbar 调用 → MainSplitView 用默认 false
            //   SettingsView 浮动 toolbar 联动: 改走 @AppStorage("floatingToolbar") 让 MainSplitView 内部直接读
            //   (后续 V-5 P2 或单独 hotfix 实施)
            sidebar: { sidebarPane },
            center: { gridPane }
        )
        // V6.17.0.2: overlay 搬进 photoGrid — rect 跟 overlay 同 space (photoGrid),
        //   视觉精准跟手 (用户报告 V6.17.0.1 矩形不跟手就是这里)
        // V6.38.2 (Phase 2): SelectionMiniToolbar .overlay(alignment: .top) 移除
        //   之前: 浮在 mainSplitPane 顶层 — 不占 layout, 跟 grid 内容重叠
        //   现在: 嵌到 gridPane 顶部 VStack (line 637 附近), layout shift 自动让 grid 下移
        // V6.74.6: 删 .overlay marquee hint block + 4 个 .animation
        //   圈选 (marquee select) 用户已知, hint 浮层反而干扰 grid 浏览 — 撤掉
        //   .animation value 三处 (allPhotos.isEmpty / isMultiSelect / selection.isEmpty) hint 用过, 删
    }
}
