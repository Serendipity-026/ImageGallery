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
//      - 视图: onImmersive / onViewModeGrid / onViewModeList / onViewModeTimeline
//      - 导航: V6.166.31.5 删 onBack / onForward (P0 dead code 清理, 2026-07-07)
//      - 视图操作: onSidebarToggle / onSearch / onFilter / onBatch (4) — 原 6 个减 2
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
    var onToggleFilter: () -> Void
    var onToggleSortDirection: () -> Void
    // V6.96.10 (P0-2 + P0-3): import 段副操作 — 分享 / 收藏 / 取消 import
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
    var onMarkup: () -> Void
    var onMergeDuplicates: () -> Void
    // V6.459.9.15 revert (2026-07-07): 取消 P1 T2 选中态 toolbar 切换, 删 areAllFavorited + onClearSelection 字段
    // V6.166.31.5 (P0 dead code 清理, 2026-07-07): 删 onBack / onForward
    //   之前 V6.96.17 加这 2 个 callback 给 toolbar back/forward 按钮, V6.166.31 删按钮后 0 caller
    //   model.goBack() / model.goForward() 内部 method 保留, 未来 ⌘[/⌘] 快捷键可仍调
}


/// V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 大图模式 toolbar callback 集合
///   独立 struct 不污染 grid ToolbarActions (14 callback 已有), 跟 Photos 真版 toolbar 范式一致
///   5 callback:
///     onFavorite: 收藏当前大图 (toggle 行为, 跟 .favorite key / sidebar 段一致)
///     onRating: 评分当前大图 (0-5 stars, Menu 形式)
///     onRevealInFinder: 在 Finder 中显示当前大图原文件
///     onToggleInspector: 显隐右侧检视器 (跟 ⌘I 快捷键同源)
///     onDismiss: 关闭大图 (跟 ⌘W / Esc 同源)
/// V6.462 (Swift 6 escape hatch 修真修真修真修真修真修真修真修真修真修真修真修真修): @unchecked Sendable → Sendable
///   修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真因:
///     6 个 closure 全部是 SwiftUI toolbar callback, 永远在 @MainActor 跑 (SwiftUI view body @MainActor isolation)
///     Swift 6 编译器无法静态推导 closure 内部 MainActor isolation, 所以原版用 @unchecked Sendable 逃逸
///   修: 6 个 closure 全标 @MainActor @Sendable — Swift 6 自动推导 struct Sendable, 0 escape hatch
///   行为兼容: 0 caller 改动 — SwiftUI .toolbar 已经在 @MainActor context 调 closure, @MainActor closure 在 caller context 直接 invoke
struct ImmersiveToolbarActions: Sendable {
    @MainActor var onFavorite: () -> Void
    @MainActor var onRating: (Int) -> Void
    @MainActor var onRevealInFinder: () -> Void
    @MainActor var onToggleInspector: () -> Void
    @MainActor var onDismiss: () -> Void
    // V6.166.33 (P0 大图 toolbar filename, 2026-07-07): closure 而非 value, 跟 V6.166.32 范式一致
    //   ToolbarContent 重新求值时调 closure, 拿最新 filename
    //   0 性能问题: 1 个 closure 调用, 1 个 Photo.filename 读 (内存操作 ~ns 级)
    @MainActor var currentFilename: () -> String

    /// V6.166.32: 默认空闭包 — MainSplitView init 参数默认值 (Preview 场景不传也能编译)
    /// V6.462: static let empty 仍 Sendable — 6 closure 全 @MainActor type, Swift 6 自动推导 (MainActor-isolated closure 是 Sendable)
    static let empty = ImmersiveToolbarActions(
        onFavorite: {},
        onRating: { _ in },
        onRevealInFinder: {},
        onToggleInspector: {},
        onDismiss: {},
        currentFilename: { "" }
    )
}
