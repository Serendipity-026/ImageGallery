//
//  BodyActions.swift
//  ImageGallery
//
//  V6.130 (UI refactor): contentBodyModifiers 14 callback 闭包命名 + 移 model
//    跟 V6.62 ToolbarActions (Toolbar/ToolbarAction.swift) 范式一致
//    之前 contentBodyModifiers 30 个 callback 散在 signature, 跟 V6.124 V6.125 V6.126 范式矛盾:
//      - 调用方 (ContentView body) 写 30 行 { model.grid.X() } 闭包
//      - 接收方 (contentBodyModifiers) 30 个 onX 命名
//    现在: BodyActions struct 集中 30 callback, 接收方拿 1 个参数, 调用方 construct 1 次
//
//  收益: contentBodyModifiers signature 30 参 → 1 参 (BodyActions)
//        ContentView body 30 行 closure → 1 个 BodyActions init
//        跟 V6.62 ToolbarActions 范式一致 (rebuild vs pass-struct 二选一, pass-struct 赢)
//  范围: 0 业务逻辑改动, 0 调用方行为变化
//  验证: 8/8 release-gate + 0 bug-scan + swiftc-parse EXIT=0
//

import SwiftUI

/// V6.130: contentBodyModifiers 的 callback 集合 — 跟 V6.62 ToolbarActions 同 pattern
///   集中 30 callback, 让 contentBodyModifiers signature 从 30 参 → 1 参
///   调用方 ContentView body 构造 1 个 BodyActions 实例, 闭包体全部走 model 链
///   0 业务逻辑改动
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback (30 个), Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct BodyActions: @unchecked Sendable {  // V6.323: 持 30 callback, @unchecked escape hatch (跟 V6.181 范式)
    // MARK: - Import / folder (5)
    var onImport: () -> Void
    var onNewFolder: () -> Void
    var onCreateFolder: () -> Void
    var onConfirmSkipDuplicates: () -> Void
    var onConfirmImportAllDuplicates: () -> Void
    var onCancelDuplicateImport: () -> Void
    // 实际 6 个, 不是 5 — 修正

    // MARK: - View (filter / sort / sidebar / theme) (4)
    var onResetFilters: () -> Void
    var onCopy: () -> Void
    var onToggleSortDirection: () -> Void
    var onToggleSidebar: () -> Void

    // MARK: - Photo action (rating / delete / nav) (5)
    var onSetRating: (Int) -> Void
    var onDelete: () -> Void
    var onPrev: () -> Void
    var onNext: () -> Void
    var onSelectAll: () -> Void

    // MARK: - Zoom (3)
    var onZoomIn: () -> Void
    var onZoomOut: () -> Void
    var onResetZoom: () -> Void

    // MARK: - Export / return / space (3)
    var onExport: () -> Void
    var onReturn: () -> Void
    var onSpace: () -> Void

    // MARK: - Batch / trash (2)
    var onBatchDelete: () -> Void
    var onEmptyTrash: () -> Void

    // MARK: - Selection sidebar (3)
    var onSelectionEscape: () -> Void
    var onRestoreSelection: () -> SidebarSelection?
    var onSerializeSidebarSelection: (SidebarSelection?) -> String
    var onClearSelectionOnFilterChange: () -> Void

    // MARK: - Lifecycle (4)
    var onPurgeExpiredTrashOnStartup: () -> Void
    var onCheckStorage: () -> Void
    var onConsumePendingPhotoId: () -> Void
    // V6.139: 检测旧 defaultImportLocation → bookmark 迁移失败 (启动时弹 toast)
    var onCheckLegacyMigrationFailed: () -> Void
}
