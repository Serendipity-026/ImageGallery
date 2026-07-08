//
//  Copy+Toolbar.swift
//  ImageGallery
//
//  V6.144.3: 抽 Copy 排序 + View 菜单 + 工具栏 段 → Copy+Toolbar.swift
//    V5.50-5 排序 (sortImportedDesc/Asc/filenameAsc/Desc/dateDesc/Asc + sortBy 5 let + 1 func, 跟 SortOption.label 配对)
//    V5.50-6 View 菜单 / UndoRedo (viewMenuXxx / undoXxx 13 let)
//    V5.50-7 工具栏 (toolbarXxx 25 let+func, 跟 MainSplitView+Navigation 配对, 跟 filterWithCount 配对)
//    之前在 Copy+UI.swift (跟 a11y 段 + V5.50-4 视图模式/菜单/Confirm/输入框 同 file, V6.144.1-2 抽走 a11y + 视图模式/菜单/Confirm/输入框)
//    抽出理由: 排序 + View 菜单 + 工具栏 都是"用户主动操作层 UI 文案" — 跟 a11y (V6.144.1) + 视图模式/菜单/Confirm/输入框 (V6.144.2) + 上下文菜单 (V6.144.4) 主题归类
//    范式: enum Copy extension (跟 V6.144.1-2 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.sortXxx / Copy.viewMenuXxx / Copy.toolbarXxx / Copy.filterWithCount 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - SortOption.label (Models) — sortXxx 配对
//    - MainSplitView+Navigation (Views/Layout) — toolbarXxx 配对
//    - FilterPopover / filter button — filterWithCount 配对
//

import Foundation

extension Copy {
    // MARK: - 排序 (V5.50-5 扩展)
    /// 7 个 label (含方向箭头) —— SortOption.label
    static let sortImportedDesc = String(localized: "sortImportedDesc", defaultValue: "导入时间 ↓")
    static let sortImportedAsc = String(localized: "sortImportedAsc", defaultValue: "导入时间 ↑")
    static let sortFilenameAsc = String(localized: "sortFilenameAsc", defaultValue: "文件名 A → Z")
    static let sortFilenameDesc = String(localized: "sortFilenameDesc", defaultValue: "文件名 Z → A")
    static let sortFileSizeDesc = String(localized: "sortFileSizeDesc", defaultValue: "文件大小 ↓")
    static let sortFileSizeAsc = String(localized: "sortFileSizeAsc", defaultValue: "文件大小 ↑")
    static let sortCustomOrder = String(localized: "sortCustomOrder", defaultValue: "自定义顺序")
    /// 4 个 shortLabel (工具栏按钮短名) —— SortOption.shortLabel
    static let sortCategoryImportTime = String(localized: "sortCategoryImportTime", defaultValue: "导入时间")
    static let sortCategoryFilename = String(localized: "sortCategoryFilename", defaultValue: "文件名")
    static let sortCategoryFileSize = String(localized: "sortCategoryFileSize", defaultValue: "文件大小")
    static let sortCategoryCustom = String(localized: "sortCategoryCustom", defaultValue: "自定义")

    // MARK: - View 菜单 / UndoRedo (V5.50-6 扩展)
    /// File > Open Recent 子菜单标题
    static let openRecent = String(localized: "openRecent", defaultValue: "最近打开")
    /// View 菜单 Toggle
    static let showSidebar = String(localized: "showSidebar", defaultValue: "显示侧边栏")
    // V6.95.1 (Part 6): 删 showDetailPanel / showInfoPanel 静态字符串 — 主窗口详情列移除
    //   之前 ⌘I/⌘⌃D 菜单 Toggle 引用这两个 key, ImageGalleryApp.swift 已删
    /// Edit 菜单 Undo/Redo (无 action 描述时)
    static let undo = String(localized: "undo", defaultValue: "撤销")
    static let redo = String(localized: "redo", defaultValue: "重做")
    /// Edit 菜单 Undo/Redo (有 action 描述时——"撤销 <desc>")
    static func undoWithAction(_ action: String) -> String { String.localizedStringWithFormat(String(localized: "undoWithAction", defaultValue: "撤销 %@"), action) }
    static func redoWithAction(_ action: String) -> String { String.localizedStringWithFormat(String(localized: "redoWithAction", defaultValue: "重做 %@"), action) }

    // MARK: - 工具栏 (V5.50-7 扩展)
    /// NSToolbar accessibility label + tooltip
    static let toolbarToggleSidebar = String(localized: "toolbarToggleSidebar", defaultValue: "切换侧边栏")
    static let toolbarExport = String(localized: "toolbarExport", defaultValue: "导出")
    static let toolbarImport = String(localized: "toolbarImport", defaultValue: "导入")
    // V6.24 (P0 #3): 工具栏快捷键提示 — hover 时显示 "导入 (⌘O)" 风格, 跟 Photos.app 范式一致
    //   之前 tooltip 只显示按钮名, 不显示快捷键, Power user 永远记不得快捷键, 新用户不知道有快捷键
    //   现在所有 toolbar item 走统一 helper: tooltip = "label\n(快捷键)"
    static let toolbarShortcutImport = "⌘O"
    static let toolbarShortcutDelete = "⌘⌫"
    // V6.58 (audit P1.7): ⌃⌘S 跟 ⌘⇧S (sort) 撞 's' 字面冲突, 改用 ⌘\
    static let toolbarShortcutToggleSidebar = "⌘\\"
    static let layoutMode = String(localized: "layoutMode", defaultValue: "布局模式")
    static let thumbnailSize = String(localized: "thumbnailSize", defaultValue: "缩略图大小")
    static let sort = String(localized: "sort", defaultValue: "排序")
    static let filter = String(localized: "filter", defaultValue: "筛选")
    static let toolbarRequiresSelection = String(localized: "toolbarRequiresSelection", defaultValue: "请先选中照片")
    /// NSToolbar 搜索 (NSSearchToolbarItem)
    static let search = String(localized: "search", defaultValue: "搜索")
    // V6.445 (P1 polish, 2026-07-05): 搜索栏 token 化 — placeholder 含 token 示例
    //   之前 V6.74.4: "搜索照片、标签…" (无 token 提示, 用户不知道有高级语法)
    //   改: placeholder 加 3 个 token 示例 (#标签 / @文件夹 / rating) — Photos 真版 Search 范式
    //   用户看到 placeholder 就能猜到支持高级搜索
    static let searchHint = String(localized: "searchHint", defaultValue: "搜索照片、标签、笔记、文件夹")
    static let searchPlaceholder = String(localized: "searchPlaceholder", defaultValue: "搜索 #标签 @文件夹 rating:>=4")
    /// V6.445 (P1 polish, 2026-07-05): 搜索语法完整帮助 — Help 菜单/Settings 详情
    ///   多 token 串联用空格分隔 (跟 Photos 真版搜索一致)
    ///   例: "海滩 #家庭 rating:>=4" → 文件名/笔记/标签/文件夹 含"海滩" + 标签含"家庭" + 评分 ≥ 4
    static let searchHelpSyntax = String(localized: "searchHelpSyntax",
        defaultValue: "搜索语法: #标签 / @文件夹 / rating:>=N (评分≥N)/ 普通文本多 token 空格分隔 AND 叠加")
    /// V6.445 (P1 polish, 2026-07-05): Photos 真版"返回全部" — 用于 searchHelpSyntax 副标题
    static let searchHelpExample = String(localized: "searchHelpExample",
        defaultValue: "例: 海滩 #家庭 rating:>=4 → 同时匹配三个条件")
    /// V6.74.4: 清空最近搜索 — .searchSuggestions 末尾 button
    static let clearRecentSearches = String(localized: "clearRecentSearches", defaultValue: "清空最近搜索")
    /// 筛选 badge——"筛选 (3)" 表示激活 3 个筛选条件
    static func filterWithCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "filterWithCount", defaultValue: "筛选 (%lld)"), count) }


}
