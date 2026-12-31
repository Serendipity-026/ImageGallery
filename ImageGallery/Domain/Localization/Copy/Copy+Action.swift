//
//  Copy+Action.swift
//  ImageGallery
//
//  Action result and error copy.
//

import Foundation

extension Copy.Action {
    // MARK: - 动作结果
    static func imported(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "importedOne", defaultValue: "已导入 1 张图片")
        }
        return String.localizedStringWithFormat(String(localized: "imported", defaultValue: "已导入 %lld 张图片"), count)
    }
    static func importedPartial(inserted: Int, failed: Int) -> String { String.localizedStringWithFormat(String(localized: "importedPartial", defaultValue: "已导入 %lld 张，%lld 张失败"), inserted, failed) }
    static func exported(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "exportedOne", defaultValue: "已导出 1 张图片")
        }
        return String.localizedStringWithFormat(String(localized: "exported", defaultValue: "已导出 %lld 张图片"), count)
    }
    static func movedToRecycleBin(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "movedToRecycleBin", defaultValue: "已移到「最近删除」（%@后永久删除）"), Copy.Models.trashRetentionDays(retentionDays)) }
    static func movedDuplicates(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "movedDuplicatesOne", defaultValue: "已移到「最近删除」 1 张重复图")
        }
        return String.localizedStringWithFormat(String(localized: "movedDuplicates", defaultValue: "已移到「最近删除」 %lld 张重复图"), count)
    }
    static func recycledBinEmptied(_ count: Int) -> String { permanentlyDeleted(count) }
    static func recordsDeletedPendingCleanup(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "recordsDeletedPendingCleanupOne", defaultValue: "已删除 1 条记录，部分文件待清理")
        }
        return String.localizedStringWithFormat(String(localized: "recordsDeletedPendingCleanup", defaultValue: "已删除 %lld 条记录，部分文件待清理"), count)
    }
    static func permanentlyDeleted(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "permanentlyDeletedOne", defaultValue: "已永久删除 1 项素材")
        }
        return String.localizedStringWithFormat(String(localized: "permanentlyDeleted", defaultValue: "已永久删除 %lld 项素材"), count)
    }
    static func restoredShort(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "restoredShortOne", defaultValue: "已恢复 1 项素材")
        }
        return String.localizedStringWithFormat(String(localized: "restoredShort", defaultValue: "已恢复 %lld 项素材"), count)
    }
    static func unavailableOriginalsFound(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "unavailableOriginalsFound", defaultValue: "有 %lld 个原文件不可用，图库记录已保留。请在 Finder 中检查文件位置。"), count) }
    static func availableOriginalsRestored(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "availableOriginalsRestored", defaultValue: "%lld 个原文件已恢复可用"), count) }
    static let relinkPanelMessage = String(localized: "relinkPanelMessage", defaultValue: "请选择对应的原文件")
    static let relinkPanelPrompt = String(localized: "relinkPanelPrompt", defaultValue: "选择原文件")
    static let relinkSucceeded = String(localized: "relinkSucceeded", defaultValue: "已重新定位原文件")
    static let relinkOperation = String(localized: "relinkOperation", defaultValue: "重新定位原文件")
    static let markupStrokeThin = String(localized: "markupStrokeThin", defaultValue: "细")
    static let markupStrokeMedium = String(localized: "markupStrokeMedium", defaultValue: "中")
    static let markupStrokeThick = String(localized: "markupStrokeThick", defaultValue: "粗")
    static let markupStrokeWidthLabel = String(localized: "markupStrokeWidth", defaultValue: "笔触粗细")
    static let tableColumnPhoto = String(localized: "tableColumnPhoto", defaultValue: "照片")
    static let tableColumnDimensions = String(localized: "tableColumnDimensions", defaultValue: "尺寸")
    static let tableColumnSize = String(localized: "tableColumnSize", defaultValue: "大小")
    static let tableColumnImportedAt = String(localized: "tableColumnImportedAt", defaultValue: "拍摄日期")
    static let tableColumnRating = String(localized: "tableColumnRating", defaultValue: "评分")
    static func ratingStarsAccessibility(_ rating: Int) -> String { String.localizedStringWithFormat(String(localized: "ratingStarsAccessibility", defaultValue: "%lld 星评分"), rating) }
    static func viewModeHelp(_ mode: String) -> String { String.localizedStringWithFormat(String(localized: "viewModeHelp", defaultValue: "显示方式：%@"), mode) }
    static func copiedToPasteboard(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "copiedToPasteboard", defaultValue: "已复制 %lld 张图片"), count)
    }

    // MARK: - 错误 (3 段式)
    static let storageError = String(localized: "storageError", defaultValue: "无法保存图片到图库。请检查磁盘空间，或在「系统设置 → 隐私与安全 → 完整磁盘访问权限」中授权 ImageGallery，然后重试。")
    static let pendingPhotoNotFound = String(localized: "pendingPhotoNotFound", defaultValue: "未找到指定照片。可能在「最近删除」或当前筛选外。")
    static func importFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "importFailed", defaultValue: "导入失败：%@"), filename) }
    static func exportFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "exportFailed", defaultValue: "导出失败：%@"), filename) }
    static func moveToRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "moveToRecycleBinFailed", defaultValue: "移到「最近删除」失败：%@"), error) }
    static func emptyRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "emptyRecycleBinFailed", defaultValue: "清空「最近删除」失败：%@"), error) }
    static let batchRatingFailed = String(localized: "batchRatingFailed", defaultValue: "批量评分失败")
    static func recycleBinFailure(_ operation: RecycleBinOperation, reason: String) -> String {
        let format: String
        switch operation {
        case .recycle: return moveToRecycleBinFailed(reason)
        case .restore: format = String(localized: "restoreItemsFailed", defaultValue: "恢复素材失败：%@")
        case .purge: format = String(localized: "purgeItemsFailed", defaultValue: "永久删除所选素材失败：%@")
        case .purgeAll: return emptyRecycleBinFailed(reason)
        case .purgeExpired: format = String(localized: "purgeExpiredFailed", defaultValue: "清理过期素材失败：%@")
        case .duplicateCleanup: format = String(localized: "duplicateCleanupFailed", defaultValue: "处理重复项失败：%@")
        }
        return String.localizedStringWithFormat(format, reason)
    }

    static func batchRenameFailure(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "batchRenameFailure", defaultValue: "批量重命名失败：%@"), reason)
    }

    // MARK: - CRUD operation errors
    static func folderOperationFailed(_ operation: FolderOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "folderCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "folderDelete", defaultValue: "删除")
        case .rename: opStr = String(localized: "folderRename", defaultValue: "重命名")
        case .reorder: opStr = String(localized: "folderReorder", defaultValue: "排序")
        }
        return String.localizedStringWithFormat(String(localized: "folderOperationFailed", defaultValue: "文件夹%@失败：%@"), opStr, error)
    }
    static func tagOperationFailed(_ operation: TagOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "tagCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "tagDelete", defaultValue: "删除")
        case .rename: opStr = String(localized: "tagRename", defaultValue: "重命名")
        case .merge: opStr = String(localized: "tagMerge", defaultValue: "合并")
        case .reorder: opStr = String(localized: "tagReorder", defaultValue: "排序")
        }
        return String.localizedStringWithFormat(String(localized: "tagOperationFailed", defaultValue: "标签%@失败：%@"), opStr, error)
    }
    static func smartFolderOperationFailed(_ operation: SmartFolderOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "smartFolderCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "smartFolderDelete", defaultValue: "删除")
        case .rename: opStr = String(localized: "smartFolderRename", defaultValue: "重命名")
        case .update: opStr = String(localized: "smartFolderUpdate", defaultValue: "更新条件")
        }
        return String.localizedStringWithFormat(String(localized: "smartFolderOperationFailed", defaultValue: "智能项目%@失败：%@"), opStr, error)
    }
    // MARK: - Photo update errors
    static func photoMetadataUpdateFailed(_ operation: PhotoMetadataOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .setNote: opStr = String(localized: "photoSetNote", defaultValue: "保存备注")
        case .setCaptureDate: opStr = String(localized: "photoSetCaptureDate", defaultValue: "设置拍摄时间")
        case .setRating: opStr = String(localized: "photoSetRating", defaultValue: "设置评分")
        case .setColorLabel: opStr = String(localized: "colorLabelUndo", defaultValue: "设置色标")
        case .clearRating: opStr = String(localized: "photoClearRating", defaultValue: "清除评分")
        case .addTag: opStr = String(localized: "photoAddTag", defaultValue: "添加标签")
        case .removeTag: opStr = String(localized: "photoRemoveTag", defaultValue: "移除标签")
        case .rename: opStr = String(localized: "photoRename", defaultValue: "重命名")
        case .batchRename: opStr = String(localized: "photoBatchRename", defaultValue: "批量重命名")
        case .batchRenameUndo: opStr = String(localized: "photoBatchRenameUndo", defaultValue: "撤销批量重命名")
        case .relink: return "\(relinkOperation)失败：\(error)"
        }
        return String.localizedStringWithFormat(String(localized: "photoMetadataUpdateFailed", defaultValue: "照片%@失败：%@"), opStr, error)
    }
    static func photoFolderMoveFailed(_ operation: PhotoFolderMoveOperation, _ folderName: String?, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .assign: opStr = String(localized: "photoFolderAssign", defaultValue: "移动到")
        case .remove: opStr = String(localized: "photoFolderRemove", defaultValue: "移出")
        }
        let folderStr: String
        if let folderName = folderName {
            folderStr = String(localized: "photoFolderNameSuffix", defaultValue: "到 %@")
                .replacingOccurrences(of: "%@", with: folderName)
        } else {
            folderStr = ""
        }
        return String.localizedStringWithFormat(String(localized: "photoFolderMoveFailed", defaultValue: "照片%@%@失败：%@"), opStr, folderStr, error)
    }
}
