//
//  Copy+Operation.swift
//  ImageGallery
//
//  Operation, drag import, duplicate cleanup, context menu, and count copy.
//

import Foundation

extension Copy {
    // MARK: - 筛选
    static let clearAllFilters = String(localized: "clearAllFilters", defaultValue: "清除全部")

    // MARK: - 拖拽导入
    static let dropReleaseToImport = String(localized: "dropReleaseToImport", defaultValue: "松开导入")
    static let dropSupportedTypes = String(localized: "dropSupportedTypes", defaultValue: "支持图片文件 / 文件夹")

    // MARK: - Confirm 对话框
    static func deletePhotosConfirm(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "deletePhotosConfirm", defaultValue: "选中的图片会移到回收站，%lld 天后自动永久清除。可在回收站中恢复。"), retentionDays) }
    static let newFolderPrompt = String(localized: "newFolderPrompt", defaultValue: "为新文件夹命名")
    static let newFolderHint = String(localized: "newFolderHint", defaultValue: "选\"跳过\"避免重复导入。")
    static let importDuplicateMessage = String(localized: "importDuplicateMessage", defaultValue: "已在图库中的图片可以选择跳过或仍要导入。")

    // MARK: - 重复图清理
    static func duplicatesFoundGroups(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesFoundGroups", defaultValue: "发现 %lld 组重复"), count) }
    static func duplicatesCleanable(_ count: Int, size: String) -> String { String.localizedStringWithFormat(String(localized: "duplicatesCleanable", defaultValue: "可清理 %lld 张 · %@"), count, size) }
    static let duplicatesNone = String(localized: "duplicatesNone", defaultValue: "暂无重复图")
    static func duplicatesExplanation(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesExplanation", defaultValue: "每组保留导入时间最近的一张，其他移到回收站（%lld 天后自动永久清除）"), retentionDays) }

    // MARK: - 上下文菜单
    static let clearRating = String(localized: "clearRating", defaultValue: "清除评分")

    // MARK: - 计数 / 辅助
    static func photoCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "photoCount", defaultValue: "%lld"), count) }
    static func yearLabel(_ year: String) -> String { year }
    static func daysBadge(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysBadge", defaultValue: "%lld"), days) }
    static func sidebarCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "sidebarCount", defaultValue: "%lld"), count) }
    static func dateSectionCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "dateSectionCount", defaultValue: "%lld 张"), count) }
    static func autoDeleteAfterDays(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "autoDeleteAfterDays", defaultValue: "%lld 天后自动永久清除"), days) }
}
