//
//  Copy+Operation.swift
//  ImageGallery
//
//  V6.145.5: 抽 Copy 筛选 + 拖拽导入 + Confirm 对话框 + 重复图清理 + 上下文菜单 + 计数/辅助 段 → Copy+Operation.swift + 主 file 收口
//    筛选 (clearAllFilters 1 let, 跟 FilterPopover 配对)
//    拖拽导入 (dropReleaseToImport / dropSupportedTypes 2 let, 跟 ContentView 拖拽配对)
//    Confirm 对话框 (deletePhotosConfirm / newFolderPrompt / newFolderHint 3, 跟 confirm dialog 配对)
//    重复图清理 (duplicatesXxx 4 func+let, V5.50-4 补充, 跟 DuplicatesView 配对)
//    上下文菜单 (clearRating 1 let, V5.50-4 补充, 跟 PhotoContextMenuModifier 配对)
//    计数 / 辅助 (photoCount / yearLabel / daysBadge / sidebarCount / dateSectionCount / autoDeleteAfterDays 6 func, 跟 StatusBar / SidebarView / DateSection / AboutSettingsView 配对)
//    之前在 Copy+Core.swift (跟 14 个 MARK 段同 file, V6.41 起点, V6.145.1-4 抽走 4 段)
//    抽出理由: 6 个段都是"操作+辅助层" — 跟 Action (V6.145.1) + EmptyState (V6.145.2) + Panel (V6.145.3) + Sidebar (V6.145.4) 主题归类
//    范式: enum Copy extension (跟 V6.145.1-4 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.clearAllFilters / Copy.dropReleaseToImport / Copy.deletePhotosConfirm / Copy.duplicatesXxx / Copy.clearRating / Copy.photoCount 等直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - FilterPopover — clearAllFilters 配对
//    - ContentView (拖拽) — dropReleaseToImport / dropSupportedTypes 配对
//    - confirm dialog — deletePhotosConfirm / newFolderPrompt / newFolderHint 配对
//    - DuplicatesView (Views/Detail) — duplicatesXxx 配对
//    - PhotoContextMenuModifier — clearRating 配对
//    - StatusBar / SidebarView / DateSection / AboutSettingsView — photoCount / yearLabel / daysBadge / sidebarCount / dateSectionCount / autoDeleteAfterDays 配对
//

import Foundation

extension Copy {
    // MARK: - 筛选
    static let clearAllFilters = String(localized: "clearAllFilters", defaultValue: "清除全部")

    // MARK: - 拖拽导入
    static let dropReleaseToImport = String(localized: "dropReleaseToImport", defaultValue: "松开导入")
    static let dropSupportedTypes = String(localized: "dropSupportedTypes", defaultValue: "支持图片文件 / 文件夹")

    // MARK: - Confirm 对话框 (V5.50-4 补充)
    static func deletePhotosConfirm(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "deletePhotosConfirm", defaultValue: "选中的图片会移到回收站，%lld 天后自动永久清除。可在回收站中恢复。"), retentionDays) }
    static let newFolderPrompt = String(localized: "newFolderPrompt", defaultValue: "为新文件夹命名")
    static let newFolderHint = String(localized: "newFolderHint", defaultValue: "选\"跳过\"避免重复导入。")
    // V6.P4.1 (Phase 4 import 打磨, 2026-07-07): 导入重复检测 dialog message — 替代误用的 newFolderHint
    //   之前 V6.64.4: .alert 文案误用 Copy.newFolderHint ("选"跳过"避免重复导入。") — 实际是 folder creation hint, 跟 import duplicate dialog 语义脱节
    //   现在: 新增专用 token importDuplicateMessage, 跟 dialog title (duplicatesFoundBreakdown) 配对 — 告诉用户做了什么 / 跳过什么
    //   范式: macOS Photos 真版 import duplicate dialog message 文案 — "已在图库中的图片可以选择跳过或仍要导入"
    static let importDuplicateMessage = String(localized: "importDuplicateMessage", defaultValue: "已在图库中的图片可以选择跳过或仍要导入。")

    // MARK: - 重复图清理 (V5.50-4 补充)
    static func duplicatesFoundGroups(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesFoundGroups", defaultValue: "发现 %lld 组重复"), count) }
    static func duplicatesCleanable(_ count: Int, size: String) -> String { String.localizedStringWithFormat(String(localized: "duplicatesCleanable", defaultValue: "可清理 %lld 张 · %@"), count, size) }
    static let duplicatesNone = String(localized: "duplicatesNone", defaultValue: "暂无重复图")
    static func duplicatesExplanation(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesExplanation", defaultValue: "每组保留导入时间最近的一张，其他移到回收站（%lld 天后自动永久清除）"), retentionDays) }

    // MARK: - 上下文菜单 (V5.50-4 补充)
    static let clearRating = String(localized: "clearRating", defaultValue: "清除评分")

    // MARK: - 计数 / 辅助 (V5.50-4 补充)
    static func photoCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "photoCount", defaultValue: "%lld"), count) }
    static func yearLabel(_ year: String) -> String { year }
    static func daysBadge(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysBadge", defaultValue: "%lld"), days) }
    static func sidebarCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "sidebarCount", defaultValue: "%lld"), count) }
    static func dateSectionCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "dateSectionCount", defaultValue: "%lld 张"), count) }
    static func autoDeleteAfterDays(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "autoDeleteAfterDays", defaultValue: "%lld 天后自动永久清除"), days) }
}
