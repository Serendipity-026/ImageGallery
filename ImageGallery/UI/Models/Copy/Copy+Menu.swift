//
//  Copy+Menu.swift
//  ImageGallery
//
//  View mode, app menu, confirmation, and text field copy.
//

import Foundation

extension Copy {
    static let menuImportFolder = String(localized: "menuImportFolder", defaultValue: "导入文件夹…")
    static let menuExport = String(localized: "menuExport", defaultValue: "导出…")
    static let menuToggleSortDirection = String(localized: "menuToggleSortDirection", defaultValue: "切换排序方向")
    static let menuImage = String(localized: "menuImage", defaultValue: "图像")
    // MARK: - 视图模式
    static let viewModeGridFull = String(localized: "viewModeGridFull", defaultValue: "缩略图视图")
    static let viewModeListFull = String(localized: "viewModeListFull", defaultValue: "列表视图")
    static let viewModeTimelineFull = String(localized: "viewModeTimelineFull", defaultValue: "时间线视图")

    // MARK: - 应用菜单
    static let previousPhoto = String(localized: "previousPhoto", defaultValue: "上一张")
    static let nextPhoto = String(localized: "nextPhoto", defaultValue: "下一张")
    static let menuSearch = String(localized: "menuSearch", defaultValue: "搜索")
    static let menuNewAlbum = String(localized: "menuNewAlbum", defaultValue: "新建相簿")
    static let menuToggleInspector = String(localized: "menuToggleInspector", defaultValue: "显示/隐藏详情面板")
    static let clearMenu = String(localized: "clearMenu", defaultValue: "清空菜单")
    static let noRecentFiles = String(localized: "noRecentFiles", defaultValue: "无最近文件")
    static func recentFile(index: Int, filename: String) -> String { String.localizedStringWithFormat(String(localized: "recentFile", defaultValue: "%lld. %@"), index, filename) }

    // MARK: - Confirm 按钮
    static let empty = String(localized: "empty", defaultValue: "清空")
    static let skipAll = String(localized: "skipAll", defaultValue: "全部跳过（保留现有）")
    static let importAll = String(localized: "importAll", defaultValue: "全部导入（可能重复）")
    static let deleteConfirmTitle = String(localized: "deleteConfirmTitle", defaultValue: "确定要删除这张图片吗？")
    static let renamePhotoTitle = String(localized: "renamePhotoTitle", defaultValue: "重命名")

    // MARK: - 输入框
    static let tagNamePlaceholder = String(localized: "tagNamePlaceholder", defaultValue: "标签名称")
    static let newFileNamePlaceholder = String(localized: "newFileNamePlaceholder", defaultValue: "新文件名")
    static let addTag = String(localized: "addTag", defaultValue: "添加标签")
}
