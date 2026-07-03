//
//  MainSplitView+Body.swift
//  ImageGallery
//
//  V6.126.3: 抽 bodyContent (V6.95.1 NavigationSplitView 装配 + 各种 modifier) 到独立 file
//    跟 V6.119-125 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 bodyContent 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//
//  关联字段:
//    - @AppStorage (sidebarColumnWidth / showSidebar / floatingToolbar) + @State (sidebarColumnVisibility / navTick / favTick / importTick)
//      全部在 MainSplitView 主 file (property wrapper 不能 extension 内 declare, 范式 — 跟 V6.96.33.2 / V6.154 修 access 一致)
//    - dropOverlay / center / sidebar 都在 extension file (V6.143 完成的 9 个 extension file)
//

import Foundation
import SwiftUI

extension MainSplitView {
    var bodyContent: some View {
        // V6.95.1 (Part 6): 删 detail 列 (主窗口只留 sidebar │ content)
        //   NavigationSplitView 两栏模式 — sidebar 折叠/列宽仍走原生 API
        //   单图详情已迁 ImmersivePhotoView 内 HStack 右列 (320pt, i 键 toggle)
        // V6.96.15 (P0-1): NavigationSplitView 加 columnVisibility 绑定
        //   之前: NavigationSplitView 自动管理 sidebar, @AppStorage 改了不会自动收起
        //   现在: .navigationSplitViewColumnWidth + .columnVisibility (showSidebar derived)
        //   toolbar button toggle showSidebar → @AppStorage 响应 → @State columnVisibility 同步
        //   NavigationSplitView 听 columnVisibility 自动收起/展开 sidebar
        //   bidirectional: 用户拖 sidebar 关闭 → columnVisibility = .detailOnly → @AppStorage 也写回
        NavigationSplitView(columnVisibility: $sidebarColumnVisibility) {
            sidebar
                // V6.96.35.1 (阶段 3 视图与窗口重构 P0-2): NavigationSplitView ideal 列宽走 @AppStorage 读 UserDefaults
                //   之前 V6.96.15: 写死 ideal: 220, 拖过的列宽重启丢失
                //   现在: ideal: sidebarColumnWidth (@AppStorage 绑 UserDefaults 同一个 key)
                //   - 启动: AppStorage 读 stored value (default 220) → NavigationSplitView 用这个 ideal
                //   - UserSettings.swift L152 sidebarColumnWidth didSet 写 UserDefaults → @AppStorage 响应 → 跨 launch 保留
                //   v1 限制: 用户运行时拖动不写回 (macOS 14 NavigationSplitView 不暴露 binding API)
                //   Photos 真版走 NSSplitView autosaveName 内部机制, SwiftUI 14 没暴露 → v1 妥协
                .navigationSplitViewColumnWidth(min: 160, ideal: sidebarColumnWidth, max: 320)
                .background(
                    // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): GeometryReader 测 sidebar 实际渲染宽度
                    //   macOS 14 SwiftUI NavigationSplitView 不暴露 column width binding API (跟 V6.96.35.1 注释同根)
                    //   范式: Color.clear + GeometryReader 测 frame + PreferenceKey 报 width (Photos 真版 NSSplitView autosaveName 替代)
                    //   0 视觉变化: Color.clear 不渲染, background 不影响 sidebar layout (测的是 sidebar 实际 frame, 不影响 sidebar 内部)
                    //   0 性能开销: GeometryReader 在 .background 嵌套, SwiftUI 内部 lazy, 拖动时 ~60Hz 触发 onPreferenceChange
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: SidebarWidthKey.self, value: geo.size.width)
                    }
                )
        } detail: {
            center
        }
        // V6.96.15 (P0-1): showSidebar ↔ sidebarColumnVisibility 双向同步
        //   showSidebar (toolbar button 改) → sidebarColumnVisibility = showSidebar ? .all : .detailOnly
        //   sidebarColumnVisibility (用户拖动 sidebar 关闭) → showSidebar = (visibility == .all)
        //   两路都同步, 视觉一致 (toolbar button 状态跟实际 sidebar 状态匹配)
        .onChange(of: showSidebar) { _, newValue in
            sidebarColumnVisibility = newValue ? .all : .detailOnly
        }
        // V6.96.32 (P2-16 polish): importProgress 0/非0 边界触发 importTick 累加
        //   监听 importProgress 从 0 → >0 (导入开始) 和 >0 → 0 (导入完成) 两个边界
        //   importTick += 1 → 双 Button (.nonRepeating) bounce 视觉锤
        .onChange(of: importProgress) { oldValue, newValue in
            // 边界检测: 0 → 非0 OR 非0 → 0 触发 tick
            let wasImporting = oldValue > 0
            let isImporting = newValue > 0
            if wasImporting != isImporting {
                importTick &+= 1
            }
        }
        .onChange(of: sidebarColumnVisibility) { _, newValue in
            let computed = (newValue != .detailOnly)
            if showSidebar != computed {
                showSidebar = computed
            }
        }
        // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): onPreferenceChange 监听 sidebar 实际 width
        //   拖动 column width → sidebar 实际 width 变 → PreferenceKey 报新值 → 这里写 @AppStorage → UserDefaults
        //   启动恢复走 v1 (V6.96.35.1): @AppStorage 读 stored value → NavigationSplitView 用这个 ideal
        //   0 视觉变化: 写回是后台动作, drag 跟 v1 视觉一致
        //   debounce 4pt 阈值: 用户拖动每 1pt 写一次 UserDefaults 太频繁, 4pt 阈值 + min/max 限内才写
        .onPreferenceChange(SidebarWidthKey.self) { width in
            // 1. 合理性检查: width 必须在 min/max 范围内 (160-320)
            //   异常值 (sidebar 折叠时 width=0) 不写, 避免 UserDefaults 污染
            guard width >= 160, width <= 320 else { return }
            // 2. debounce: 4pt 阈值才写, 避免拖动期间每帧写 UserDefaults
            //   220 default → 拖到 280 → 5 次写 (224, 232, ..., 280)
            //   4pt 阈值: 220 default → 拖到 280 → 15 次写 (224, 228, ..., 280)
            //   Photos 真版 NSSplitView autosaveName 内部也是 1Hz 写
            guard abs(width - sidebarColumnWidth) >= 4 else { return }
            sidebarColumnWidth = Double(width)
        }
        // V6.296 (P1 polish toolbar 视觉分组真根因): .toolbar → .safeAreaInset 自绘 toolbar
        //   之前 V6.93 / V6.96.35: .toolbar { toolbarContent() } — 走 SwiftUI 系统 .windowToolbarStyle(.unified)
        //     .unified 强制整个 toolbar 1 个大圆角矩形 grouped background, 5 个方案都改不掉 (V6.282-295)
        //   修法: 删 .toolbar 系统, 改 .safeAreaInset(edge: .top) 注入自绘 MainToolbarView
        //     - 完全绕开 .unified / .unifiedCompact / .expanded 任何 windowToolbarStyle
        //     - 每个 button 走 .toolbarSoloCluster() helper (V6.296 改 60% opacity + 0.5pt border) 自带 1 圆角矩形
        //     - 视觉: window title bar 1 行 (traffic lights + window title) + 自绘 toolbar 1 行, 段间 8pt native gap
        //   0 业务代码改动 (button action / shortcut / 视觉锤 100% 等价)
        .safeAreaInset(edge: .top, spacing: 0) {
            MainToolbarView(
                searchText: $searchText,
                sortOption: $sortOption,
                viewMode: $viewMode,
                thumbnailSize: $thumbnailSize,
                filterState: $filterState,
                showingFilter: $showingFilter,
                showingSortPopover: $showingSortPopover,
                canGoBack: canGoBack,
                canGoForward: canGoForward,
                selectionEmpty: selectionEmpty,
                recentSearches: recentSearches,
                onSearchSubmit: onSearchSubmit,
                toolbarActions: toolbarActions
            )
        }
        // V6.95.12 (V-4 P2 T11): toolbar 浮动模式 — conditional modifier
        //   false: 系统默认 (跟 V6.85 现状一致)
        //   true: .thickMaterial 玻璃 + 顶部 padding 留白 (Photos 真版"floating" 近似)
        //   SwiftUI 限制: 真 floating capsule 需 AppKit NSToolbar + custom NSView, 此处用
        //   .thickMaterial + padding 模拟"浮岛感" — 视觉接近 Photos 真版浮动模式
        // V6.296: 删 .modifier(FloatingToolbarModifier) — 自绘 toolbar 不走 SwiftUI .toolbar 系统
        //   之前 V6.95.12: FloatingToolbarModifier 走 .toolbarBackground(.thickMaterial) — 需 .toolbar 系统
        //   现在: 0 个 SwiftUI .toolbar, .toolbarBackground 无效, 删
        // V6.296: 删 .searchable — 自绘 toolbar 内有 custom search field (MainToolbarView.searchField)
        //   之前 V6.74.4: .searchable(text: $searchText, placement: .toolbar) — 走 SwiftUI 系统 .toolbar
        //     .unified 大圆角矩形覆盖搜索框, 视觉 0 分组
        //   修: 删 .searchable, MainToolbarView 内嵌 HStack(magnifying glass + TextField + clear)
        //   0 业务代码改动 (searchText binding / onSearchSubmit 闭包 100% 等价)
        .scrollDisabled(isBoxSelecting)
        // V6.296: 删 .toolbarRole(.editor) — 自绘 toolbar 不走 SwiftUI .toolbar 系统
        //   之前 V6.85: .toolbarRole(.editor) — editor role 影响 item 视觉锤/间距
        //   现在: 0 个 SwiftUI .toolbar item (改 .safeAreaInset 自绘), editor role 无效, 删
        // V6.95.50 (drop import bug fix): .onDrop(of: [.fileURL]) → .dropDestination(for: URL.self)
        //   之前: .onDrop(of: [.fileURL]) 跟 cell .draggable 的 ProxyRepresentation(fileURL) 同 type
        //         → 用户拖选已选 cell 时外层 onDrop 也识别 fileURL → isDropTargeted=true → 弹 import overlay
        //         (用户反馈 "拖选照片时弹出来导入提示")
        //   现在: .dropDestination(for: URL.self) 走 SwiftUI Transferable API (新),
        //         内部 self-source check 识别 "这是从自己 cell 拖出的", 不触发外部 drop target
        //         拖外部 fileURL (Finder) 仍然正常触发 import
        //   范式: macOS 14+ 推荐 .dropDestination(for:) 替代 .onDrop(of:)
        .dropDestination(for: URL.self) { urls, _ in
            // 调用原 onDrop callback 处理
            // 包装为 NSItemProvider 兼容 — 内部 importVM.handleDrop 接受 [NSItemProvider]
            // V6.95.50: 简化 — 直接处理 URL 列表
            let providers = urls.map { url in
                NSItemProvider(object: url as NSURL)
            }
            return onDrop(providers)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .overlay {
            if isDropTargeted {
                dropOverlay
                    .transition(.opacity)
            }
        }
    }
}
