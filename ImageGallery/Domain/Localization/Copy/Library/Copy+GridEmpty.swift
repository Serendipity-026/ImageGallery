//
//  Copy+GridEmpty.swift
//  ImageGallery
//
//  Grid, list, thumbnail, empty state, and batch rename copy.
//

import Foundation

extension Copy.Library {
    // MARK: - 网格/列表 + 日期分组
    // PhotoThumbnailView — drag 计数 + a11y hint
    static func thumbnailDragCount(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "thumbnailDragCountOne", defaultValue: "共 1 张")
        }
        return String.localizedStringWithFormat(String(localized: "thumbnailDragCount", defaultValue: "共 %lld 张"), count)
    }
    static let thumbnailAccessibilityHint = String(localized: "thumbnailAccessibilityHint", defaultValue: "单击切换选中, 双击进入沉浸式查看, 右键显示更多操作")
    // Main grid titles
    static func gridTitleSearch(_ query: String) -> String {
        String.localizedStringWithFormat(String(localized: "gridTitleSearch", defaultValue: "搜索: %@"), query)
    }
    static let gridTitleRecent7Days = String(localized: "gridTitleRecent7Days", defaultValue: "最近 7 天")
    static let gridTitleLargeFiles = String(localized: "gridTitleLargeFiles", defaultValue: "大文件（>5MB）")

    // MARK: - 空态 + 圈选提示 + 批量重命名 + TrashDetail hint
    static func hintTrashAutoPurge(days: Int) -> String {
        String.localizedStringWithFormat(String(localized: "hintTrashAutoPurge", defaultValue: "删除的素材会出现在这里，%@后自动永久清除"), Copy.Models.trashRetentionDays(days))
    }
    // BatchRenameSheet — 模板 / 预览 section title + 重名 warning (%lld)
    static let batchRenameTemplateTitle = String(localized: "batchRenameTemplateTitle", defaultValue: "模板")
    static let batchRenamePreviewTitle = String(localized: "batchRenamePreviewTitle", defaultValue: "预览")
    static func batchRenameCollisionWarning(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "batchRenameCollisionWarning", defaultValue: "预览中有 %lld 个重名文件，应用时会自动添加 _1、_2 等后缀。"), count)
    }
}
