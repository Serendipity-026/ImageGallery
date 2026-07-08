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
//      / importProgress / recentSearches @Binding (主 file) — 透传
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
                // V6.283: 3 callback 字段保留 (ToolbarAction struct 字段), toolbar 不显示 button 但 menu / context menu 仍调用
                onImport: { model.importVM.startImport() },
                onExport: { model.grid.batchExport() },
                onDelete: {
                    if let photo = model.grid.immersivePhoto {
                        model.immersiveDelete(photo: photo)
                    } else {
                        model.grid.handleDelete()
                    }
                },
                onToggleFilter: { model.grid.resetFilters() },
                onToggleSortDirection: { model.toggleSortDirection() },
                // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
                onShare: {
                    guard !model.grid.shouldThrottleShareRequest() else { return }
                    let urls = model.grid.shareSelectedURLs()
                    guard !urls.isEmpty else { return }
                    model.grid.sharingURLs = urls
                },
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
                onMarkup: { model.grid.showingMarkupSheet = true },
                onMergeDuplicates: { model.grid.keepNewestPerDuplicateGroup() },
                // V6.459.9.15 revert (2026-07-07): 取消 P1 T2 选中态 toolbar 切换, 删 areAllFavorited + onClearSelection 注入
                // V6.74.5: 删 onToggleDetail 注入 — ⓘ 按钮从 toolbar 撤掉, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
            ),
            // V6.95.16.8-9: 删 floatingToolbar 调用 (init 参数 + ContentView 调用)
            //   MainSplitView.floatingToolbar 用默认 false (改 @AppStorage 内部读)
            searchText: Bindable(model.grid).searchText,
            sortOption: bindableGrid.sortOption,
            viewMode: Bindable(model).viewMode,
            // V6.180.1: Bindable(settings).thumbnailSize 替代手写 Binding
            //   UserSettings 是 @Observable class, SwiftUI iOS 17+ 自动生成 binding
            //   跟 V6.95 段 Bindable(model).viewMode 范式一致
            thumbnailSize: Bindable(settings).thumbnailSize,
            // V6.180.1: Bindable(model).filterState 替代手写 Binding
            filterState: Bindable(model).filterState,
            // V6.453 (P2 polish rollback, 2026-07-06): 删 toolbar 评分 chip 段, filterMinRating binding 同步撤掉
            //   toolbar 评分 chip 段回退 (用户要求), FilterPanel 内 ratingSection 保留作为唯一评分过滤入口
            //   行为 0 改: filterState.minRating 字段保留, PhotoGridView filterMinRating 仍从 ContentView scope @Binding 透传
            //     (ContentView+GridPane.swift 直接读 model.filterState.minRating — 跟 chip 段解耦)
            //   节省: 6 chip × 28pt ≈ 168pt toolbar 横向空间
            // V6.458.4 (P1 fix, 2026-07-06): 补 read-only binding 注释
            //   之前 audit 误判: "set: { _ in } 是死设" — 实际是只读 binding pattern, 正确做法
            //   selectionEmpty / selectionSingle 在 MoreToolbarMenu 里仅 .disabled(selectionEmpty) 读
            //   set: { _ in } 符合 SwiftUI read-only binding 范式, 等价于 .constant(...) 但保留 source 同步
            //   验证: grep "selectionEmpty\." / "selectionSingle\." 全项目, 0 处写操作
            //   行为: 跟 V6.95.1 part 6 follow-up-10 一致 (沉浸式期间删除按钮可用, 走 immersiveDelete)
            selectionEmpty: Binding(
                get: { model.grid.selection.selectedIDs.isEmpty },
                set: { _ in }  // V6.458.4: read-only, 写路径走 model.grid.selection = .empty
            ),
            selectionSingle: Binding(
                get: { model.grid.selection.selectedIDs.count == 1 },
                set: { _ in }  // V6.458.4: read-only, 写路径走 model.grid.selection.selectedIDs
            ),
            // V6.458.4 (P1 fix, 2026-07-06): 补 importProgress read-only binding 注释
            //   importProgress 在 MainSplitView 里仅读 .fraction 显示进度条 (ProgressView value)
            //   set: { _ in } 跟上面 selectionEmpty 同 read-only pattern
            //   写路径走 model.importVM.importProgress = ImportProgress(...) (导入生命周期)
            // V6.95.51 (P3 修): 用 ImportProgress.fraction 真源, 替 ContentView 外重复算
            importProgress: Binding(get: {
                model.importVM.importProgress?.fraction ?? 0.0
            }, set: { _ in }),  // V6.458.4: read-only
            // V6.180.1: Bindable(model.grid).recentSearches 替代手写 Binding
            recentSearches: Bindable(model.grid).recentSearches,
            // V6.459.9.1 (P0 Swift 6 Bindable 修复, 2026-07-07): 改 Binding(get:set:) 替代 Bindable(model.grid).filterDuplicates
            //   之前: Bindable(model.grid).filterDuplicates — Bindable dynamic member lookup 走 stored property
            //         但 filterDuplicates 是 computed var (读 currentSidebarSelection), 不是 @ObservationIgnored stored
            //         Swift 6 strict mode 报 "Cannot assign to property: 'filterDuplicates' is a get-only property"
            //   修: 显式 Binding(get:set:) — get 读 computed var, set: { _ in } read-only (跟 selectionEmpty / importProgress 同 pattern, V6.458.4)
            //   行为兼容: MainSplitView 只读 isInDuplicatesMode 显示 Merge button, 不写, read-only binding 完全够用
            isInDuplicatesMode: Binding(
                get: { model.grid.filterDuplicates },
                set: { _ in }  // V6.459.9.1: read-only, 写路径走 sidebarSelection = .duplicates 触发 computed var 重算
            ),
            // V6.74.4: 搜索提交时记录最近搜索 — Photos 范式 (回车 / 失焦)
            onSearchSubmit: { model.grid.recordRecentSearch($0) },
            // V6.95.16.8: 删 floatingToolbar 调用 — MainSplitView 用默认 false
            //   原因: V6.95.12 加 floatingToolbar 参数后, ContentView 调用一直 build 错
            //     (V6.95.16.2/.3/.4/.5/.6/.7 连续 6 个 hotfix 都修不好)
            //   swift 编译器在 generic struct init 上对 @ViewBuilder 闭包命名调用有特殊处理
            //   方案: 删 floatingToolbar 调用 → MainSplitView 用默认 false
            //   SettingsView 浮动 toolbar 联动: 改走 @AppStorage("floatingToolbar") 让 MainSplitView 内部直接读
            //   (后续 V-5 P2 或单独 hotfix 实施)
            // V6.166.34.2 (P0 init 顺序修复, 2026-07-07): folders/tags 在 immersiveBinding 之前
            //   之前 V6.166.32 caller 顺序是 immersiveBinding → immersiveActions → folders → tags → sidebar → center
            //     跟 MainSplitView init 形参顺序 (onSearchSubmit → folders → tags → immersiveBinding → immersiveActions → sidebar → center) 不一致
            //     Swift 报 "Argument 'folders' must precede argument 'immersiveBinding'"
            //   修: folders/tags 挪到 immersiveBinding 之前, 跟 init 形参顺序对齐
            // V6.409.1 (bug fix): V6.317 删的 2 个传参加回 — filter popover FilterPanelView 真用
            //   从 ContentView scope @Query 拿 folders/allTags, 透传给 MainSplitView
            //   0 行为变化 (V6.317 当时 audit 错认 dead — PhotoToolbarFilter.swift:93 是真 reader)
            folders: folders,
            tags: allTags,
            immersiveBinding: Bindable(model.grid).immersivePhotoID,
            immersiveActions: ImmersiveToolbarActions(
                onFavorite: { photoDetailCommands.favorite += 1 },
                onRating: { rating in
                    photoDetailCommands.ratingValue = rating
                    photoDetailCommands.rating += 1
                },
                onRevealInFinder: { photoDetailCommands.revealInFinder += 1 },
                onToggleInspector: { photoDetailCommands.toggleInspector += 1 },
                onDismiss: { photoDetailCommands.dismiss += 1 },
                // V6.166.33: filename 从 model.grid.immersivePhoto 派生
                //   model.grid.immersivePhoto 是 computed var, 读 .filename 触发 SwiftData fetch
                //   切图时 model.grid.immersivePhotoID 变 → immersivePhoto 派生变 → filename 变
                //   SwiftUI 监听到 binding 变 → toolbar 重新求值 → Text 显示新 filename
                currentFilename: { model.grid.immersivePhoto?.filename ?? "" }
            ),
            sidebar: { sidebarPane },
            // V6.459.4 (P4 fix, 2026-07-06): 完整方案 C — center closure 决定 detail column 内容
            //   nil → gridPane; 非 nil → NavigationStack { PhotoDetailView } 由 ImmersivePhotoStackWrapper 接管
            //   退栈: model.grid.exitImmersive() 清 immersivePhotoID → nil → 自动回 gridPane
            //   Photos 真版范式: sidebar 显隐状态 (@AppStorage) 在大图期间持续生效, 跟 V6.459.3 折中版一样的视觉一致
            //
            // V6.459.4.3 (P0 bug fix, 2026-07-06): 修 Bindable 误用 + Photos 真版 sidebar selection 行为说明
            //   1. 修 Bindable(model.grid).immersivePhotoID 误用 — Bindable 创建 binding wrapper,
            //      dynamic member lookup 读 `.foo` 等价于直接读 model.grid.immersivePhotoID,
            //      但 Bindable 不触发 SwiftUI 追踪 (@Observable class 通过引用追踪).
            //      修: 直接 model.grid.immersivePhotoID 读值 — 意图清晰 + 编译器优化更好
            //   2. Photos 真版行为说明: sidebar selection (.duplicates/.recentlyDeleted/.unfiled 等)
            //      通过 gridPane 内部的 PhotoGridPane filter 参数自动应用:
            //        - filterDuplicates = model.grid.filterDuplicates (computed 读 currentSidebarSelection)
            //        - filterInTrash = model.grid.filterInTrash
            //        - filterUnfiled = model.grid.filterUnfiled
            //        - filterRecent7Days = model.grid.filterRecent7Days
            //        - filterLargeFiles = model.grid.filterLargeFiles
            //      sidebar 选 .duplicates → gridPane 内部 filterDuplicates=true → 显示去重后缩略图
            //      跟 Photos.app 真版 macOS Sonoma+ 行为一致 (缩略图列表, 不是 V3.6.15 "操作中心" 模式)
            center: {
                // V6.459.4.3: 直接读 model.grid.immersivePhotoID — 修 Bindable 误用
                if model.grid.immersivePhotoID != nil {
                    // 沉浸态分支: NavigationStack 接管 detail column
                    //   path: NavigationPath 由 GridViewModel.immersivePhotoID 派生 (UUID? Hashable)
                    //   .navigationDestination 销毁/创建 PhotoDetailView 进/退栈
                    //   这里绑一个临时 @State path, 用 onChange 同步到 grid.immersivePhotoID
                    //   ⚠️ SwiftUI 在 NavigationSplitView detail 内支持 NavigationStack — macOS 14+ 稳定
                    ImmersivePhotoStackWrapper(
                        immersiveBinding: Bindable(model.grid).immersivePhotoID,
                        snapshot: model.grid.visiblePhotos,
                        commandTokens: photoDetailCommands,
                        onDismiss: {
                            model.grid.exitImmersive()
                        },
                        onDelete: { photo in
                            model.immersiveDelete(photo: photo)
                            model.grid.exitImmersive()
                        },
                        onError: { msg in model.showToast(msg, type: .error) },
                        onFavorite: { photo in
                            let target: Int = photo.isFavoriteComputed ? 0 : 5
                            model.grid.batchSetRating(target)
                        },
                        onRating: { photo, rating in
                            model.grid.batchSetRating(rating)
                        }
                    )
                } else {
                    gridPane
                }
            }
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
