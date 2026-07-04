//
//  ToolbarAction.swift
//  ImageGallery
//
//  V6.150.2: 抽 MainSplitToolbar ToolbarActions → MainSplitToolbar+Actions.swift
//    struct ToolbarActions (L78-L112, 35 行, 14 个 callback 集合)
//      - V6.62 起点: SwiftUI 工具栏动作合集 — 替代 AppKit NSToolbar 回调链
//      - V6.74.5 删 onToggleDetail — 用户不要 toolbar 上 ⓘ 按钮, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
//      - V6.95.0 删所有 `= {}` 默认闭包 — 默认空闭包掩盖未注入 bug (toolbar 按钮点了无响应). 调用方全传参
//    14 callback (按调用方分类):
//      - 文件操作: onImport / onExport / onDelete (3)
//      - 视图: onQuickLook / onImmersive / onViewModeGrid / onViewModeList / onViewModeTimeline (5)
//      - 导航: onBack / onForward / onSidebarToggle / onSearch / onFilter / onBatch (6)
//    之前在 MainSplitToolbar.swift (主 file, V6.150.1 抽走 Style 后剩 134 行, 含 ToolbarActions + FloatingToolbarModifier; V6.271 主 file 删除, 头注释并入 PhotoToolbarView.swift)
//    抽出理由: ToolbarActions 14 callback 独立 — 跟 Style (V6.150.1) + Floating (V6.150.3) 主题归类
//    范式: struct 跨 file 抽 (跟 V6.150.1 范式一致)
//    0 业务改动, ToolbarActions 跨 file 可见
//
//  关联字段:
//    - MainSplitToolbar 主 file 留 FloatingToolbarModifier (V6.150.3 抽)
//    - 调用方 (ContentView 工具栏) — ToolbarActions 实例化传 callback
//

import SwiftUI

/// V6.95.0: 删所有 `= {}` 默认闭包 — 默认空闭包掩盖未注入 bug (toolbar 按钮点了无响应). 调用方全传参.
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback (14 个), Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct ToolbarActions: @unchecked Sendable {  // V6.323: 持 14 callback, @unchecked escape hatch (跟 V6.181 范式)
    var onImport: () -> Void
    var onExport: () -> Void
    var onDelete: () -> Void
    var onQuickLook: () -> Void
    var onToggleFilter: () -> Void
    var onToggleSortDirection: () -> Void
    // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
    //   onShare: 弹 NSSharingServicePicker — ContentView +Lifecycle .onReceive(.shareRequested) 监听
    //   onFavorite: 把选中照片评分设为 5 (Photo.isFavoriteComputed: rating >= 5 = 收藏), toggle 行为
    //   onImportCancel: 取消当前 import task (Photos 真版进度条 X 取消按钮)
    var onShare: () -> Void
    var onFavorite: () -> Void
    var onImportCancel: () -> Void
    // V6.96.15 (P0-3): moreMenuSection 用的 3 个 callback
    //   onRotateLeft/Right: 旋转当前选中照片 (Photos 真版 ... 菜单第 1 段)
    //   onRevealInFinder: 在 Finder 中显示文件 (第 2 段)
    //   onMarkup 复用: 标注 (第 3 段, 跟 V6.94.1 Edit menu ⌘M 同源)
    var onRotateLeft: () -> Void
    var onRotateRight: () -> Void
    var onRevealInFinder: () -> Void
    // V6.96.15 (P0-3): moreMenuSection 标注 callback — 跟 V6.94.1 Edit menu ⌘M 同源
    //   onMarkup: post .markupRequested notification → ContentView +Lifecycle .onReceive 监听
    //     → model.grid.showingMarkupSheet = true → MarkupSheet 弹
    //   V6.96.15 注释说"onMarkup 复用"但漏加 struct 字段, Xcode 16 编译报
    //     "Value of type ToolbarActions has no member onMarkup" (MainSplitView.swift:950)
    //   修: 加 onMarkup: () -> Void 字段
    var onMarkup: () -> Void
    // V6.96.17 (P0-2): back/forward navigation — Photos 真版 toolbar ⫷/⫸ 按钮
    //   onBack: 调 model.goBack() — 弹 backStack 顶端, 当前 push forwardStack
    //   onForward: 调 model.goForward() — 弹 forwardStack 顶端, 当前 push backStack
    var onBack: () -> Void
    var onForward: () -> Void
}
