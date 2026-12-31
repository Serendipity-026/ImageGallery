//
//  Copy+Detail.swift
//  ImageGallery
//
//  Detail panel microcopy and undo descriptions.
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - DetailView (Views/Detail) — detailPrevHelp / detailNextHelp / detailLoadFailed / detailShowInFinder / undoXxx 配对
//

import Foundation

extension Copy.Detail {
    static let adjustCaptureDate = String(localized: "adjustCaptureDate", defaultValue: "调整日期与时间…")
    static let captureDateEditorTitle = String(localized: "captureDateEditorTitle", defaultValue: "调整拍摄时间")
    static func captureDateEditorCount(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "captureDateEditorCount", defaultValue: "将为 %lld 张照片设置同一拍摄时间。原片不会被修改。"),
            count
        )
    }
    static let undoEditNote = String(localized: "undoEditNote", defaultValue: "编辑照片备注")
    static func undoEditCaptureDate(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "undoEditCaptureDate", defaultValue: "编辑 %lld 张照片的拍摄时间"),
            count
        )
    }
    // MARK: - 详情面板
    /// Page position inside a PDF document opened in the viewer.
    static func viewerPDFPagePosition(current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "viewerPDFPagePosition", defaultValue: "第 %lld 页 / 共 %lld 页"),
            current,
            total
        )
    }
    // DetailView 顶部导航按钮 .help tooltip
    static let detailPrevHelp = String(localized: "detailPrevHelp", defaultValue: "上一张 (←)")
    static let detailNextHelp = String(localized: "detailNextHelp", defaultValue: "下一张 (→)")
    // DetailView bigImageCard 错误态: caption + '在 Finder 中显示' button.
    static let emptyDocument = String(localized: "emptyDocument", defaultValue: "文档内容为空")
    static let unreadablePDF = String(localized: "unreadablePDF", defaultValue: "无法显示此 PDF")
    static let detailLoadFailed = String(localized: "detailLoadFailed", defaultValue: "无法读取文件, 可能已被移动或删除")
    static let detailShowInFinder = String(localized: "detailShowInFinder", defaultValue: "在 Finder 中显示")
    // DetailView undo description (含 tag.name / filename 插值, %@)
    static func undoRemoveTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRemoveTag", defaultValue: "移除标签 %@"), tagName)
    }
    static func undoRename(_ filename: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRename", defaultValue: "重命名为 %@"), filename)
    }
    static func undoAddTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoAddTag", defaultValue: "添加标签 %@"), tagName)
    }

}
