//
//  Copy+Feedback.swift
//  ImageGallery
//
//  Markup, speech feedback, and undo copy.
//

import Foundation

extension Copy.Feedback {
    //   跟 undoRotate 同 pattern — %lld 张照片 (虽然 markup 实际只 1 张, 但统一 pattern)
    static func undoMarkup(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoMarkup", defaultValue: "标注 %lld 张照片"), count)
    }
    /// 标注保存失败 toast
    static var markupSaveFailed: String {
        String(localized: "markupSaveFailed", defaultValue: "标注保存失败")
    }
    /// 旧默认导入位置迁移失败
    static var legacyImportLocationMigrationFailed: String {
        String(localized: "legacyImportLocationMigrationFailed", defaultValue: "旧版默认导入位置无法迁移, 请在偏好设置中重新选择")
    }
    static var markupMenu: String {
        String(localized: "markupMenu", defaultValue: "标注...")
    }
    static var markupSheetDone: String {
        String(localized: "markupSheetDone", defaultValue: "完成")
    }
    static var markupSheetCancel: String {
        String(localized: "markupSheetCancel", defaultValue: "取消")
    }
    // MarkupTool.localized label
    static func markupTool(_ rawValue: String) -> String {
        switch rawValue {
        case "pen":    return String(localized: "markupToolPen", defaultValue: "钢笔")
        case "marker": return String(localized: "markupToolMarker", defaultValue: "记号笔")
        case "eraser": return String(localized: "markupToolEraser", defaultValue: "橡皮擦")
        case "lasso":  return String(localized: "markupToolLasso", defaultValue: "套索")
        default:       return rawValue
        }
    }

    // speak 反馈 (含 filename %@)
    static func speakOnePhoto(_ filename: String) -> String {
        String.localizedStringWithFormat(String(localized: "speakOnePhoto", defaultValue: "已选 1 项素材，文件名 %@"), filename)
    }
    static func speakMultiplePhotos(_ count: Int, firstFilename: String) -> String {
        String.localizedStringWithFormat(String(localized: "speakMultiplePhotos", defaultValue: "已选 %lld 项素材，第一项 %@"), count, firstFilename)
    }
    // undo descriptions (delete 1/多)
}
