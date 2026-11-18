//
//  Copy+AlbumOverview.swift
//  ImageGallery
//
//  Album overview and album folder management copy.
//

import Foundation

extension Copy {
    // MARK: - 相簿概览

    static let albumOverviewEmptyTitle = String(localized: "albumOverviewEmptyTitle", defaultValue: "还没有相簿")
    static let albumOverviewEmptyMessage = String(localized: "albumOverviewEmptyMessage", defaultValue: "创建相簿后，它会显示在这里。")
    static let albumOverviewSearch = String(localized: "albumOverviewSearch", defaultValue: "搜索相簿")
    static let albumPin = String(localized: "albumPin", defaultValue: "置顶相簿")
    static let albumUnpin = String(localized: "albumUnpin", defaultValue: "取消置顶")
    static let albumFolderNone = String(localized: "albumFolderNone", defaultValue: "不放入文件夹")
    static let albumMoveToFolder = String(localized: "albumMoveToFolder", defaultValue: "移到相簿文件夹")
    static let albumResetCover = String(localized: "albumResetCover", defaultValue: "恢复自动封面")
    static let albumAdjustOrder = String(localized: "albumAdjustOrder", defaultValue: "调整顺序")
    static let albumAdjustOrderHint = String(localized: "albumAdjustOrderHint", defaultValue: "拖动相簿到理想位置。置顶相簿仍会优先显示。")
    static let albumFolderManage = String(localized: "albumFolderManage", defaultValue: "管理文件夹")

    // MARK: - 相簿文件夹管理

    static let albumFolderManagerTitle = String(localized: "albumFolderManagerTitle", defaultValue: "管理相簿文件夹")
    static let albumFolderManageHint = String(localized: "albumFolderManageHint", defaultValue: "文件夹只整理相簿的显示层级，不会移动或删除其中的照片。")
    static let albumFolderName = String(localized: "albumFolderName", defaultValue: "文件夹名称")
    static let albumFolderAdd = String(localized: "albumFolderAdd", defaultValue: "添加")
    static let albumFolderEmptyTitle = String(localized: "albumFolderEmptyTitle", defaultValue: "还没有相簿文件夹")
    static let albumFolderEmptyMessage = String(localized: "albumFolderEmptyMessage", defaultValue: "创建文件夹后，可在相簿菜单中将相簿放入其中。")
    static let albumFolderDeleteHint = String(localized: "albumFolderDeleteHint", defaultValue: "删除文件夹；其中相簿会保留。")
    static let albumFolderParent = String(localized: "albumFolderParent", defaultValue: "上级文件夹")
    static let albumFolderTopLevel = String(localized: "albumFolderTopLevel", defaultValue: "顶层")

    // MARK: - 相簿 sheet 通用动作

    static let albumSheetSave = String(localized: "albumSheetSave", defaultValue: "保存")
}
