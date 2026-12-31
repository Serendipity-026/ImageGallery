//
//  Copy+Sidebar.swift
//  ImageGallery
//
//  Sidebar button, row, and section copy.
//

import Foundation

extension Copy.Navigation {
    // MARK: - 侧栏 / 按钮
    static let newFolder = String(localized: "newFolder", defaultValue: "新建文件夹")
    static let newAlbum = String(localized: "newAlbum", defaultValue: "新建项目")
    static let newTag = String(localized: "newTag", defaultValue: "新建标签")
    static let folderNamePlaceholder = String(localized: "folderNamePlaceholder", defaultValue: "项目名称")
    static let cancel = String(localized: "cancel", defaultValue: "取消")
    static let create = String(localized: "create", defaultValue: "创建")
    static let confirm = String(localized: "confirm", defaultValue: "确定")
    static let delete = String(localized: "delete", defaultValue: "删除")
    static let rename = String(localized: "rename", defaultValue: "重命名")
    static let renameAlbum = String(localized: "renameAlbum", defaultValue: "重命名项目")
    static let renameTag = String(localized: "renameTag", defaultValue: "重命名标签")
    static let deleteAlbum = String(localized: "deleteAlbum", defaultValue: "删除项目")

    // MARK: - 侧栏 label
    // 智能文件夹 row label
    static let sidebarAll = String(localized: "sidebarAll", defaultValue: "全部")
    static let sidebarAllAlbums = String(localized: "sidebarAllAlbums", defaultValue: "全部项目")
    static let sidebarAllTags = String(localized: "sidebarAllTags", defaultValue: "全部标签")
    static let sidebarUnfiled = String(localized: "sidebarUnfiled", defaultValue: "待整理")
    static let sidebarDuplicates = String(localized: "sidebarDuplicates", defaultValue: "重复项")
    static let sidebarRecent7Days = String(localized: "sidebarRecent7Days", defaultValue: "最近 7 天")
    static let sidebarLargeFiles = String(localized: "sidebarLargeFiles", defaultValue: "大文件（>5MB）")
    static let sidebarRecentlyDeleted = String(localized: "sidebarRecentlyDeleted", defaultValue: "最近删除")
    // section header
    static let sidebarLibrary = String(localized: "sidebarLibrary", defaultValue: "图库")
    static let sidebarSectionBrowse = String(localized: "sidebarSectionBrowse", defaultValue: "图库")
    static let sidebarSectionOrganize = String(localized: "sidebarSectionOrganize", defaultValue: "整理")
    static let sidebarMoreItems = String(localized: "sidebarMoreItems", defaultValue: "更多项目")
    static let sidebarSectionAlbums = String(localized: "sidebarSectionAlbums", defaultValue: "项目")
    static let sidebarAlbumRoleHint = String(localized: "sidebarAlbumRoleHint", defaultValue: "按主题归集素材")
    static let sidebarSectionSmartFolders = String(localized: "sidebarSectionSmartFolders", defaultValue: "智能项目")
    static let sidebarSectionFolders = String(localized: "sidebarSectionFolders", defaultValue: "我的文件夹")
    static let sidebarSectionTags = String(localized: "sidebarSectionTags", defaultValue: "标签")
    static let sidebarTagRoleHint = String(localized: "sidebarTagRoleHint", defaultValue: "跨项目标记素材属性")
    static let triageAddToAlbumAndContinue = String(localized: "triageAddToAlbumAndContinue", defaultValue: "加入项目并继续")
    static let sidebarSectionRecycleBin = String(localized: "sidebarSectionRecycleBin", defaultValue: "最近删除")
    // 标签 section 空态
    static let emptyNoTags = String(localized: "emptyNoTags", defaultValue: "还没有标签")
    static let emptyNoTagsHint = String(localized: "emptyNoTagsHint", defaultValue: "新建一个标签，给照片打上分类标记")
}
