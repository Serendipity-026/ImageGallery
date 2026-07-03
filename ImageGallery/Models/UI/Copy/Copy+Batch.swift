//
//  Copy+Batch.swift
//  ImageGallery
//
//  V6.147.3: 抽 Copy V6.37.9 Restore + Batch 操作 + Export/Import panel 段 → Copy+Batch.swift + 主 file 收口
//    V6.37.9 子段 3: 批量操作层
//      - Restore: toastRestored (1 func, 跟恢复 deleted photo 配对)
//      - Batch rename: toastBatchRenameSuccess / toastBatchRenameCollisions / toastBatchRenameUndoPartialFail (3 func, 跟 GridViewModel+BatchRename 配对, V6.58 audit P1.4 撞名 _1.._9999 报告)
//      - Batch move / trash: toastBatchMoveFetchFailed (V6.62 P3.1+P3.2 拖拽 fetch 失败) / toastTrashFetchFailed (V6.95.0 区别于 move) (2 func)
//      - Batch rate: undoRate (1 func, 跟 batch rating undo 配对)
//      - Export / Import panel: exportPanelTitle / importPanelTitle (2 let, 跟 ExportPanel / ImportPanel 配对)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 + V6.37.9 5 子段 同 file, V6.147.1-2 抽走段 A+B 后剩段 C)
//    抽出理由: Restore+Batch+Export 都是"批量操作层" — 跟 Status+Alert+选空+rotate (V6.147.1) + Markup+Speak+Undo (V6.147.2) 主题归类
//    范式: enum Copy extension (跟 V6.147.1-2 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.toastRestored / Copy.toastBatchXxx / Copy.undoRate / Copy.exportPanelTitle / Copy.importPanelTitle 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - GridViewModel+BatchRename (Models/ViewModel) — toastBatchRenameXxx 配对
//    - ContentViewModel (拖拽) — toastBatchMoveFetchFailed / toastTrashFetchFailed 配对
//    - UndoManager — undoRate 配对
//    - ExportPanel / ImportPanel (Views) — exportPanelTitle / importPanelTitle 配对
//

import Foundation

extension Copy {
    static var undoDeleteOne: String { String(localized: "undoDeleteOne", defaultValue: "删除 1 张照片") }
    static func undoDeleteMany(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoDeleteMany", defaultValue: "删除 %lld 张照片"), count)
    }
    // V6.37.9: NSOpenPanel 标题——Export / Import 弹窗用
    //   V6.147.3 抽 Copy+Batch 时漏建 (注释提了, Swift 字段没建), V6.169.13 补
    static let exportPanelTitle = String(localized: "exportPanelTitle", defaultValue: "Choose Export Location")
    static let importPanelTitle = String(localized: "importPanelTitle", defaultValue: "Choose Photos or Folder")
    // restore / moved toast
    static func toastRestored(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRestored", defaultValue: "已恢复 %lld 张图片"), count)
    }
    static func toastMovedToRecycleBinCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastMovedToRecycleBinCount", defaultValue: "已移到回收站 %lld 张"), count)
    }
    // folder unfiled fallback
    static let folderNameUnfiledFallback = String(localized: "folderNameUnfiledFallback", defaultValue: "未整理")
    // undo description for batch move (%lld + %@)
    static func undoMoveToFolder(_ count: Int, folderName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoMoveToFolder", defaultValue: "移动 %lld 张照片到 %@"), count, folderName)
    }
    // batch rename undo + 3 toast
    static func undoBatchRename(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoBatchRename", defaultValue: "批量重命名 %lld 张照片"), count)
    }
    static func toastBatchRenamePartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenamePartialFail", defaultValue: "部分重命名失败:%lld 张"), count)
    }
    static func toastBatchRenameSuccess(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameSuccess", defaultValue: "已重命名 %lld 张照片"), count)
    }
    // V6.58 (audit P1.4): BatchRenameTemplate 极端撞名 _1.._9999 耗尽 报告
    static func toastBatchRenameCollisions(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameCollisions", defaultValue: "%lld 张照片重命名跳过（已有 _1.._9999 同名文件）"), count)
    }
    // V6.62 (P3.1 + P3.2): drag-drop fetch 失败 toast — 之前 try? 静默 fail-open
    static func toastBatchMoveFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchMoveFetchFailed", defaultValue: "移动照片失败：%@"), reason)
    }
    // V6.95.0: trash drag-drop fetch 失败 — 区别于 move (P3.1 一直错用 move 文案)
    static func toastTrashFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastTrashFetchFailed", defaultValue: "删除照片失败：%@"), reason)
    }
    static func toastBatchRenameUndoPartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameUndoPartialFail", defaultValue: "部分撤销失败:%lld 张"), count)
    }
    // batch rating undo description
    static func undoRate(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoRate", defaultValue: "评分 %lld 星"), rating)
    }
    // Export / Import panel title
}
