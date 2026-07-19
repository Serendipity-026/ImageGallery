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

extension Copy {
    static let undoEditNote = String(localized: "undoEditNote", defaultValue: "编辑照片备注")
    // MARK: - 详情面板
    // DetailView 顶部导航按钮 .help tooltip
    static let detailPrevHelp = String(localized: "detailPrevHelp", defaultValue: "上一张 (←)")
    static let detailNextHelp = String(localized: "detailNextHelp", defaultValue: "下一张 (→)")
    // DetailView bigImageCard 错误态: caption + '在 Finder 中显示' button.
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
