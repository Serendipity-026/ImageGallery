//
//  Copy+AlbumOverview.swift
//  ImageGallery
//
//  Album overview and album folder management copy.
//

import Foundation

extension Copy.Library {
    // MARK: - 相簿概览

    static let albumOverviewEmptyTitle = String(localized: "albumOverviewEmptyTitle", defaultValue: "还没有项目")
    static let albumOverviewEmptyMessage = String(localized: "albumOverviewEmptyMessage", defaultValue: "创建项目后，它会显示在这里。")
    static let albumOverviewSearch = String(localized: "albumOverviewSearch", defaultValue: "搜索项目")
    static let albumPin = String(localized: "albumPin", defaultValue: "置顶项目")
    static let albumUnpin = String(localized: "albumUnpin", defaultValue: "取消置顶")
    static let albumFolderNone = String(localized: "albumFolderNone", defaultValue: "不放入文件夹")
    static let albumMoveToFolder = String(localized: "albumMoveToFolder", defaultValue: "移到项目文件夹")
    static let albumResetCover = String(localized: "albumResetCover", defaultValue: "恢复自动封面")
    static let albumAdjustOrder = String(localized: "albumAdjustOrder", defaultValue: "调整顺序")
    static let albumAdjustOrderHint = String(localized: "albumAdjustOrderHint", defaultValue: "拖动项目到理想位置。置顶项目仍会优先显示。")
    static let albumFolderManage = String(localized: "albumFolderManage", defaultValue: "管理文件夹")

    // MARK: - 相簿文件夹管理

    static let albumFolderManagerTitle = String(localized: "albumFolderManagerTitle", defaultValue: "管理项目文件夹")
    static let albumFolderManageHint = String(localized: "albumFolderManageHint", defaultValue: "文件夹只整理项目的显示层级，不会移动或删除其中的素材。")
    static let albumFolderName = String(localized: "albumFolderName", defaultValue: "文件夹名称")
    static let albumFolderAdd = String(localized: "albumFolderAdd", defaultValue: "添加")
    static let albumFolderEmptyTitle = String(localized: "albumFolderEmptyTitle", defaultValue: "还没有项目文件夹")
    static let albumFolderEmptyMessage = String(localized: "albumFolderEmptyMessage", defaultValue: "创建文件夹后，可在项目菜单中将项目放入其中。")
    static let albumFolderDeleteHint = String(localized: "albumFolderDeleteHint", defaultValue: "删除文件夹；其中项目会保留。")
    static let albumFolderParent = String(localized: "albumFolderParent", defaultValue: "上级文件夹")
    static let albumCreateChild = String(localized: "albumCreateChild", defaultValue: "新建子项目")
    static let albumMoveToParent = String(localized: "albumMoveToParent", defaultValue: "移动项目至")
    static let albumFolderTopLevel = String(localized: "albumFolderTopLevel", defaultValue: "顶层")

    // MARK: - 相簿 sheet 通用动作

    static let albumSheetSave = String(localized: "albumSheetSave", defaultValue: "保存")
}
