//
//  Copy+Toolbar.swift
//  ImageGallery
//
//  Sort, View menu, undo/redo, toolbar, and search copy.
//

import Foundation

extension Copy.Navigation {
    // MARK: - 排序
    /// 7 个 label (含方向箭头) —— SortOption.label
    static let sortImportedDesc = String(localized: "sortImportedDesc", defaultValue: "拍摄时间 ↓")
    static let sortImportedAsc = String(localized: "sortImportedAsc", defaultValue: "拍摄时间 ↑")
    static let sortFilenameAsc = String(localized: "sortFilenameAsc", defaultValue: "文件名 A → Z")
    static let sortFilenameDesc = String(localized: "sortFilenameDesc", defaultValue: "文件名 Z → A")
    static let sortFileSizeDesc = String(localized: "sortFileSizeDesc", defaultValue: "文件大小 ↓")
    static let sortFileSizeAsc = String(localized: "sortFileSizeAsc", defaultValue: "文件大小 ↑")
    static let sortCustomOrder = String(localized: "sortCustomOrder", defaultValue: "自定义顺序")
    /// 4 个 shortLabel (工具栏按钮短名) —— SortOption.shortLabel
    static let sortCategoryImportTime = String(localized: "sortCategoryImportTime", defaultValue: "拍摄时间")
    static let sortCategoryFilename = String(localized: "sortCategoryFilename", defaultValue: "文件名")
    static let sortCategoryFileSize = String(localized: "sortCategoryFileSize", defaultValue: "文件大小")
    static let sortCategoryCustom = String(localized: "sortCategoryCustom", defaultValue: "自定义")

    // MARK: - View 菜单 / UndoRedo
    /// File > Open Recent 子菜单标题
    static let openRecent = String(localized: "openRecent", defaultValue: "最近打开")
    /// View 菜单 Toggle
    static let showSidebar = String(localized: "showSidebar", defaultValue: "显示侧边栏")
    /// Edit 菜单 Undo/Redo (无 action 描述时)
    static let undo = String(localized: "undo", defaultValue: "撤销")
    static let redo = String(localized: "redo", defaultValue: "重做")
    /// Edit 菜单 Undo/Redo (有 action 描述时——"撤销 <desc>")
    static func undoWithAction(_ action: String) -> String { String.localizedStringWithFormat(String(localized: "undoWithAction", defaultValue: "撤销 %@"), action) }
    static func redoWithAction(_ action: String) -> String { String.localizedStringWithFormat(String(localized: "redoWithAction", defaultValue: "重做 %@"), action) }

    // MARK: - 窗口副标题
    /// 标题下的范围计数。未选中时说明当前范围内有多少照片。
    static func workspacePhotoCount(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "workspacePhotoCountOne", defaultValue: "共 1 项")
        }
        return String.localizedStringWithFormat(
            String(localized: "workspacePhotoCount", defaultValue: "共 %lld 张照片"),
            count
        )
    }

    // MARK: - 工具栏
    /// NSToolbar accessibility label + tooltip
    static let toolbarToggleSidebar = String(localized: "toolbarToggleSidebar", defaultValue: "切换侧边栏")
    static let toolbarExport = String(localized: "toolbarExport", defaultValue: "导出")
    static let toolbarImport = String(localized: "toolbarImport", defaultValue: "导入")
    static let toolbarShortcutImport = "⌘O"
    static let toolbarShortcutDelete = "⌘⌫"
    static let toolbarShortcutToggleSidebar = "⌃⌘S"
    static let layoutMode = String(localized: "layoutMode", defaultValue: "布局模式")
    static let thumbnailSize = String(localized: "thumbnailSize", defaultValue: "缩略图大小")
    static let sort = String(localized: "sort", defaultValue: "排序")
    static let filter = String(localized: "filter", defaultValue: "筛选")
    static let toolbarRequiresSelection = String(localized: "toolbarRequiresSelection", defaultValue: "请先选中照片")
    /// NSToolbar 搜索 (NSSearchToolbarItem)
    static let search = String(localized: "search", defaultValue: "搜索")
    static let searchHint = String(localized: "searchHint", defaultValue: "搜索照片")
    static let searchPlaceholder = String(localized: "searchPlaceholder", defaultValue: "搜索 #标签 @文件夹 rating:>=4")
    /// 搜索语法完整帮助
    static let searchHelpSyntax = String(localized: "searchHelpSyntax",
        defaultValue: "搜索语法: #标签 / @文件夹 / rating:>=N (评分≥N)/ 普通文本多 token 空格分隔 AND 叠加")
    /// 搜索语法示例
    static let searchHelpExample = String(localized: "searchHelpExample",
        defaultValue: "例: 海滩 #家庭 rating:>=4 → 同时匹配三个条件")
    /// 清空最近搜索
    static let clearRecentSearches = String(localized: "clearRecentSearches", defaultValue: "清空最近搜索")
    /// 筛选 badge——"筛选 (3)" 表示激活 3 个筛选条件
    static func filterWithCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "filterWithCount", defaultValue: "筛选 (%lld)"), count) }

    /// 查看器工具栏「幻灯片」菜单项
    static let viewerToggleSlideshow = String(localized: "viewerToggleSlideshow", defaultValue: "开始或停止幻灯片")

}
