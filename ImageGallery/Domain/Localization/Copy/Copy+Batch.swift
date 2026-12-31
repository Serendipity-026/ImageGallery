//
//  Copy+Batch.swift
//  ImageGallery
//
//  Batch operation, restore, export, and import copy.
//

import Foundation

extension Copy.Batch {
    static var undoDeleteOne: String { String(localized: "undoDeleteOne", defaultValue: "将 1 项素材移到「最近删除」") }
    static func undoDeleteMany(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoDeleteMany", defaultValue: "将 %lld 项素材移到「最近删除」"), count)
    }
    static func undoRestore(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "undoRestoreOne", defaultValue: "恢复 1 项素材")
        }
        return String.localizedStringWithFormat(String(localized: "undoRestore", defaultValue: "恢复 %lld 项素材"), count)
    }

    // Export / Import panel titles
    static let exportPanelTitle = String(localized: "exportPanelTitle", defaultValue: "选择导出位置")
    static let exportPanelPrompt = String(localized: "exportPanelPrompt", defaultValue: "导出")
    // Export progress
    static let exportProgressCancelling = String(localized: "exportProgressCancelling", defaultValue: "正在取消导出")
    static func exportProgressSummary(current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "exportProgressSummary", defaultValue: "正在导出 %1$lld / %2$lld"),
            current,
            total
        )
    }
    static let importPanelTitle = String(localized: "importPanelTitle", defaultValue: "选择文件或文件夹")
    // restore / moved toast
    static func toastRestored(_ count: Int) -> String { Copy.Action.restoredShort(count) }
    static func toastMovedToRecycleBinCount(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "toastMovedToRecycleBinCountOne", defaultValue: "已将 1 项素材移到「最近删除」")
        }
        return String.localizedStringWithFormat(String(localized: "toastMovedToRecycleBinCount", defaultValue: "已将 %lld 项素材移到「最近删除」"), count)
    }
    // folder unfiled fallback
    static let folderNameUnfiledFallback = String(localized: "folderNameUnfiledFallback", defaultValue: "未整理")
    static let allAlbumsTitle = String(localized: "allAlbumsTitle", defaultValue: "全部项目")
    static let allTagsTitle = String(localized: "allTagsTitle", defaultValue: "全部标签")
    // undo description for batch move (%lld + %@)
    static func undoMoveToFolder(_ count: Int, folderName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoMoveToFolder", defaultValue: "移动 %lld 项素材到 %@"), count, folderName)
    }
    static func toastMovedToFolder(_ count: Int, folderName: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastMovedToFolder", defaultValue: "已将 %lld 项素材移至 %@"), count, folderName)
    }
    static func toastAlbumMembership(_ count: Int, albumName: String, isAdded: Bool) -> String {
        let format = isAdded
            ? String(localized: "toastAddedToAlbum", defaultValue: "已将 %lld 项素材加入项目 %@")
            : String(localized: "toastRemovedFromAlbum", defaultValue: "已将 %lld 项素材移出项目 %@")
        return String.localizedStringWithFormat(format, count, albumName)
    }
    static func toastTagMembership(_ count: Int, tagName: String, isAdded: Bool) -> String {
        let format = isAdded
            ? String(localized: "toastAddedTag", defaultValue: "已为 %lld 项素材添加标签 %@")
            : String(localized: "toastRemovedTag", defaultValue: "已从 %lld 项素材移除标签 %@")
        return String.localizedStringWithFormat(format, count, tagName)
    }
    static func toastRated(_ count: Int, rating: Int) -> String {
        if rating == 0 {
            return String.localizedStringWithFormat(String(localized: "toastRatingCleared", defaultValue: "已清除 %lld 项素材的评分"), count)
        }
        return String.localizedStringWithFormat(String(localized: "toastRated", defaultValue: "已将 %lld 项素材评为 %lld 星"), count, rating)
    }
    static func toastColorLabel(_ count: Int, colorName: String?) -> String {
        if let colorName {
            return String.localizedStringWithFormat(String(localized: "toastColorLabelSet", defaultValue: "已将 %lld 项素材的色标设为 %@"), count, colorName)
        }
        return String.localizedStringWithFormat(String(localized: "toastColorLabelCleared", defaultValue: "已清除 %lld 项素材的色标"), count)
    }
    static func dropPreviewApply(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "dropPreviewApply", defaultValue: "松开整理 %lld 项"), count)
    }
    static let dropPreviewNoChange = String(localized: "dropPreviewNoChange", defaultValue: "已在此处")
    // Batch rename undo and toast copy
    static func undoBatchRename(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoBatchRename", defaultValue: "批量重命名 %lld 个文件"), count)
    }
    static func toastBatchRenamePartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenamePartialFail", defaultValue: "部分重命名失败：%lld 项"), count)
    }
    static func toastBatchRenameSuccess(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameSuccess", defaultValue: "已重命名 %lld 个文件"), count)
    }
    static func toastBatchRenameCollisions(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameCollisions", defaultValue: "%lld 个文件重命名跳过（已有 _1.._9999 同名文件）"), count)
    }
    static func toastBatchMoveFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchMoveFetchFailed", defaultValue: "移动素材失败：%@"), reason)
    }
    static func toastTrashFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastTrashFetchFailed", defaultValue: "删除素材失败：%@"), reason)
    }
    static func toastBatchRenameUndoPartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameUndoPartialFail", defaultValue: "部分撤销失败：%lld 项"), count)
    }
    // batch rating undo description
    static func undoRate(_ rating: Int) -> String {
        if rating == 0 { return String(localized: "undoClearRating", defaultValue: "清除评分") }
        return String.localizedStringWithFormat(String(localized: "undoRate", defaultValue: "评分 %lld 星"), rating)
    }
}
