//
//  Copy+Core.swift
//  ImageGallery
//
//  Copy enum 核心微文案 (Actions + Sidebar + FilterImport 段)
//  V6.41 (UI refactor): 从 Copy.swift 抽出 — 1 抽 134 行 (1-indexed 20-153)
//
//  抽走段 (3 个 MARK group):
//   - 动作结果 (imported / exported / movedToRecycleBin / copiedToPasteboard / 7 func)
//   - 错误 (3 段式: storageError / pendingPhotoNotFound / importFailed / 7 func+let)
//   - 空态 (含引导: emptyLibrary / emptyRecycleBin / selectAPhoto / 5+ let)
//   - 详情面板 (photoPosition / 2 func)
//   - 状态栏 (statusBarXxx 6 let)
//   - 设置面板 (settingsXxx 3 let + 1 func)
//   - 侧栏 / 按钮 (sidebarXxx / newXxx / addXxx 7 let)
//   - V6.14.3 侧栏 label i18n 化 (sidebarSectionXxx 8 let + emptyNoTags / emptyNoTagsHint)
//   - 筛选 (clearAllFilters 1 let)
//   - 拖拽导入 (dropReleaseToImport / dropSupportedTypes 2 let)
//   - Confirm 对话框 (deletePhotosConfirm / newFolderPrompt / newFolderHint 3)
//   - 重复图清理 (duplicatesXxx 4 func+let)
//   - 上下文菜单 (clearRating 1 let)
//   - 计数 / 辅助 (photoCount / yearLabel / daysBadge / sidebarCount / dateSectionCount / autoDeleteAfterDays 6 func)
//
//  范式: enum Copy extension (跟 struct extension 同范式, static let/func 跨 file 调 OK)
//   - 跟 V6.96.33.2 MainSplitView+Navigation 抽 navTick 范式一致
//   - 0 业务逻辑改动, 0 调用方变化 (Copy.imported 等直接访问 OK)
//
//  V5.50-2 + V5.50-3 + V5.50-4: 微文案字典 (microcopy dictionary)——所有用户可见字符串统一来源
//  V6.95.16 (V-5 T6): 失败态重试文案 + tooltip
//  V6.95.50: 段名独立保留 (sidebarSectionFolders 跟 sidebarSectionAlbums 区分)
//  V6.37.9 printf 修复: copiedToPasteboard 用 printf 而非 Swift 字面拼接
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
