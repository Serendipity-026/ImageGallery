//
//  Copy+Feedback.swift
//  ImageGallery
//
//  V6.147.2: 抽 Copy V6.37.9 Markup 标注 + Speak 朗读 + Undo delete 段 → Copy+Feedback.swift
//    V6.37.9 子段 2: 操作反馈层
//      - Markup (V6.94.1 P0 #3, V6.138/V6.139 后续): undoMarkup / markupSaveFailed / legacyImportLocationMigrationFailed / markupMenu / markupSheetDone / markupSheetCancel / markupTool (7 let+func, 跟 MarkupService / MarkupSheet 配对)
//      - Speak (V6.95.16 V-5 T6 反馈): speakOnePhoto / speakMultiplePhotos (2 func, 跟 speak 朗读配对, 含 filename %@ 插值)
//      - Undo delete: undoDeleteOne / undoDeleteMany (2 let+func, 跟 delete undo 配对)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 + V6.37.9 5 子段 同 file, V6.147.1 抽走 Status+Alert+选空+rotate 后剩段 B+C)
//    抽出理由: Markup+Speak+Undo 都是"操作反馈/动作层" — 跟 Status+Alert+选空+rotate (V6.147.1) + Restore+Batch+Export (V6.147.3) 主题归类
//    范式: enum Copy extension (跟 V6.147.1 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.undoMarkup / Copy.markupSaveFailed / Copy.speakXxx / Copy.undoDeleteXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - MarkupService / MarkupSheet (Views/Detail) — markupXxx 配对
//    - Settings.init (V6.139) — legacyImportLocationMigrationFailed 配对
//    - ContentViewModel.speak (V6.95.16) — speakXxx 配对
//    - UndoManager — undoMarkup / undoDeleteXxx 配对
//

import Foundation

extension Copy {
    //   跟 undoRotate 同 pattern — %lld 张照片 (虽然 markup 实际只 1 张, 但统一 pattern)
    static func undoMarkup(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoMarkup", defaultValue: "标注 %lld 张照片"), count)
    }
    /// V6.138: 标注保存失败 toast (context.save 抛错, 数据没写进 SwiftData)
    ///   callback 由 MarkupService.applyMarkup 触发, MarkupSheet 接 ContentViewModel 后转 toast
    static var markupSaveFailed: String {
        String(localized: "markupSaveFailed", defaultValue: "标注保存失败")
    }
    /// V6.139: 旧默认导入位置 (V6.39.1 存 file:// 绝对路径) → security-scoped bookmark 迁移失败
    ///   启动时检测, Settings.init() 写 legacyMigrationFailed=true, ContentViewModel.checkLegacyMigrationFailed 弹 toast
    ///   "默认导入位置无法迁移, 请在偏好设置中重新选择"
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
    // V6.94.1: MarkupTool.localized label — 4 个工具 (pen/marker/eraser/lasso)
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
        String.localizedStringWithFormat(String(localized: "speakOnePhoto", defaultValue: "已选 1 张照片，文件名 %@"), filename)
    }
    static func speakMultiplePhotos(_ count: Int, firstFilename: String) -> String {
        String.localizedStringWithFormat(String(localized: "speakMultiplePhotos", defaultValue: "已选 %lld 张照片，第一张 %@"), count, firstFilename)
    }
    // undo descriptions (delete 1/多)
}
