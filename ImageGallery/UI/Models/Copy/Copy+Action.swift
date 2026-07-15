//
//  Copy+Action.swift
//  ImageGallery
//
//  Action result and error copy.
//

import Foundation

extension Copy {
    // MARK: - 动作结果
    static func imported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "imported", defaultValue: "已导入 %lld 张图片"), count) }
    static func importedPartial(inserted: Int, failed: Int) -> String { String.localizedStringWithFormat(String(localized: "importedPartial", defaultValue: "已导入 %lld 张，%lld 张失败"), inserted, failed) }
    static func exported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "exported", defaultValue: "已导出 %lld 张图片"), count) }
    static func movedToRecycleBin(_ count: Int, retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "movedToRecycleBin", defaultValue: "已移到回收站（%lld 天后永久删除）"), count, retentionDays) }
    static func movedDuplicates(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "movedDuplicates", defaultValue: "已移到回收站 %lld 张重复图"), count) }
    static func recycledBinEmptied(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "recycledBinEmptied", defaultValue: "已清空回收站（%lld 张）"), count) }
    static func copiedToPasteboard(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "copiedToPasteboard", defaultValue: "已复制 %lld 张图片"), count)
    }

    // MARK: - 错误 (3 段式)
    static let storageError = String(localized: "storageError", defaultValue: "无法保存图片到图库。请检查磁盘空间，或在「系统设置 → 隐私与安全 → 完整磁盘访问权限」中授权 ImageGallery，然后重试。")
    static let pendingPhotoNotFound = String(localized: "pendingPhotoNotFound", defaultValue: "未找到指定照片。可能在回收站或当前筛选外。")
    static func importFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "importFailed", defaultValue: "导入失败：%@"), filename) }
    static func exportFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "exportFailed", defaultValue: "导出失败：%@"), filename) }
    static func moveToRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "moveToRecycleBinFailed", defaultValue: "移到回收站失败：%@"), error) }
    static func emptyRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "emptyRecycleBinFailed", defaultValue: "清空回收站失败：%@"), error) }
    static let batchRatingFailed = String(localized: "batchRatingFailed", defaultValue: "批量评分失败")
    static func recycleBinOperationFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "recycleBinOperationFailed", defaultValue: "回收站操作失败：%@"), error) }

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
        case .reorder: opStr = String(localized: "tagReorder", defaultValue: "排序")
        }
        return String.localizedStringWithFormat(String(localized: "tagOperationFailed", defaultValue: "标签%@失败：%@"), opStr, error)
    }
    static func smartFolderOperationFailed(_ operation: SmartFolderOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "smartFolderCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "smartFolderDelete", defaultValue: "删除")
        }
        return String.localizedStringWithFormat(String(localized: "smartFolderOperationFailed", defaultValue: "智能文件夹%@失败：%@"), opStr, error)
    }
    // MARK: - Photo update errors
    static func photoMetadataUpdateFailed(_ operation: PhotoMetadataOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .setRating: opStr = String(localized: "photoSetRating", defaultValue: "设置评分")
        case .clearRating: opStr = String(localized: "photoClearRating", defaultValue: "清除评分")
        case .addTag: opStr = String(localized: "photoAddTag", defaultValue: "添加标签")
        case .removeTag: opStr = String(localized: "photoRemoveTag", defaultValue: "移除标签")
        case .rename: opStr = String(localized: "photoRename", defaultValue: "重命名")
        case .batchRename: opStr = String(localized: "photoBatchRename", defaultValue: "批量重命名")
        case .batchRenameUndo: opStr = String(localized: "photoBatchRenameUndo", defaultValue: "撤销批量重命名")
        case .relink: opStr = "重新定位原片"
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
