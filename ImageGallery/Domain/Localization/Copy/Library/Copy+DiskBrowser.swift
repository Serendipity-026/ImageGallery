//
//  Copy+DiskBrowser.swift
//  ImageGallery
//
//  Copy for the local-folder browser: sidebar entry, browser chrome, viewer
//  controls and the folder picker panel.
//

import Foundation

extension Copy.Library {
    // MARK: - Sidebar

    static let diskSidebarSectionTitle = String(localized: "diskSidebarSectionTitle", defaultValue: "文件夹")
    static let diskSidebarAddFolderHelp = String(localized: "diskSidebarAddFolderHelp", defaultValue: "添加本地文件夹")
    static let diskSidebarAddFolderFailedTitle = String(localized: "diskSidebarAddFolderFailedTitle", defaultValue: "无法添加文件夹")

    // MARK: - Folder picker

    static let diskFolderChooseMessage = String(localized: "diskFolderChooseMessage", defaultValue: "选择要浏览的文件夹。文件保留在原位置，不会复制到素材库。")
    static let diskFolderChoosePrompt = String(localized: "diskFolderChoosePrompt", defaultValue: "选择文件夹")
    static let diskFolderFallback = String(localized: "diskFolderFallback", defaultValue: "文件夹")

    // MARK: - Browser

    static let diskBrowserUnreadableFolder = String(localized: "diskBrowserUnreadableFolder", defaultValue: "无法读取文件夹")
    static let diskBrowserReselectFolder = String(localized: "diskBrowserReselectFolder", defaultValue: "重新选择文件夹…")
    static let diskBrowserNoMatchingFiles = String(localized: "diskBrowserNoMatchingFiles", defaultValue: "没有匹配的文件")
    static let diskBrowserClearSearchAndFilters = String(localized: "diskBrowserClearSearchAndFilters", defaultValue: "清除搜索和筛选")
    static let diskBrowserEmptyFolder = String(localized: "diskBrowserEmptyFolder", defaultValue: "此文件夹为空")
    static let diskBrowserEnclosingFolder = String(localized: "diskBrowserEnclosingFolder", defaultValue: "上一级")
    static let diskBrowserQuickLook = String(localized: "diskBrowserQuickLook", defaultValue: "快速查看")
    static let diskBrowserRefresh = String(localized: "diskBrowserRefresh", defaultValue: "刷新")
    static let diskBrowserSearchPlaceholder = String(localized: "diskBrowserSearchPlaceholder", defaultValue: "搜索当前文件夹")
    static let diskBrowserOpenFolder = String(localized: "diskBrowserOpenFolder", defaultValue: "打开文件夹")
    static let diskBrowserOpenFile = String(localized: "diskBrowserOpenFile", defaultValue: "查看文件")
    static let diskBrowserReadFailurePrefix = String(localized: "diskBrowserReadFailurePrefix", defaultValue: "请检查磁盘连接和文件夹访问权限。")
    static let diskBrowserKindFolder = String(localized: "diskBrowserKindFolder", defaultValue: "文件夹")
    static let diskBrowserKindFile = String(localized: "diskBrowserKindFile", defaultValue: "文件")

    // MARK: - Viewer

    static let diskViewerBackToFolder = String(localized: "diskViewerBackToFolder", defaultValue: "返回文件夹")
    static let diskViewerPreviousItem = String(localized: "diskViewerPreviousItem", defaultValue: "上一个")
    static let diskViewerNextItem = String(localized: "diskViewerNextItem", defaultValue: "下一个")
    static let diskViewerZoomToFit = String(localized: "diskViewerZoomToFit", defaultValue: "适合窗口")

    // MARK: - Sidebar tree

    static let diskTreeCollapse = String(localized: "diskTreeCollapse", defaultValue: "折叠")
    static let diskTreeExpand = String(localized: "diskTreeExpand", defaultValue: "展开")
    static let diskTreeAuthorizeFolder = String(localized: "diskTreeAuthorizeFolder", defaultValue: "授权访问文件夹…")
    static let diskTreeAuthorizeFolderHelp = String(localized: "diskTreeAuthorizeFolderHelp", defaultValue: "授权访问文件夹")
    static let diskTreeRemoveFromSidebar = String(localized: "diskTreeRemoveFromSidebar", defaultValue: "从侧栏移除")
}
