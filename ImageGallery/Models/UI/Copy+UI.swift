//
//  Copy+UI.swift
//  ImageGallery
//
//  Copy enum UI 微文案 (Accessibility + ViewMode + Toolbar 段)
//  V6.41.1 (UI refactor): 从 Copy.swift 抽出 — 1 抽 248 行 (1-indexed 21-268)
//
//  抽走段 (12 个 MARK group):
//   - V6.22.2 (P2 #8): VoiceOver / a11y 标签 (accessibilitySelected / accessibilityUnselected / accessibilityPhotoLabel / 1 func + 17 let)
//   - 视图模式 (V5.50-4 扩展: viewModeGrid / viewModeList / viewModeTimeline 3 let)
//   - 应用菜单 (V5.50-4 扩展: appMenuFile / appMenuEdit / appMenuView / appMenuWindow / appMenuHelp 5 let)
//   - Confirm 按钮 (V5.50-4 扩展: confirmAction / confirmCancel / confirmDelete 3 let + 5 confirmXxx 5 let)
//   - 输入框 (V5.50-4 扩展: textFieldXxx 7 let)
//   - 排序 (V5.50-5 扩展: sortByXxx 5 let + 1 func)
//   - View 菜单 / UndoRedo (V5.50-6 扩展: viewMenuXxx / undoXxx 13 let)
//   - 工具栏 (V5.50-7 扩展: toolbarXxx 25 let+func, 跟 MainSplitView+Navigation 配对)
//   - 上下文菜单 / 详情面板 (V5.50-8 扩展: contextMenuXxx / detailXxx 21 let+func)
//   - V6.08: 详情面板错误 toast (toastBatchMoveFetchFailed / toastTrashFetchFailed / 4 let+func)
//   - P4.2: 批量重命名 (batchRenameXxx 13 let+func)
//   - P4.1.1: 智能文件夹 (smartFolderXxx 8 let+func, 跟 GridViewModel+BatchRename 配对)
//
//  范式: enum Copy extension (跟 V6.41 Copy+Core 范式一致)
//   - 跟 V6.96.33.2 MainSplitView+Navigation 抽 navTick 范式一致
//   - 0 业务逻辑改动, 0 调用方变化 (Copy.accessibilityXxx / Copy.viewModeXxx 等直接访问 OK)
//
//  V5.50-4 ~ V5.50-8: 微文案字典扩展 (应用菜单 / 视图模式 / 工具栏 / 上下文菜单)
//  V6.08: 详情面板错误 toast 入库 (跟 batchMove / batchRating 配对)
//  V6.22.2 (P2 #8): VoiceOver / a11y 标签 (a11y 集中收口, 30 个 a11y 字面量统一走 i18n)
//  P4.1.1 / P4.2: 智能文件夹 / 批量重命名 (跟 GridViewModel+BatchRename 配对)
//  V6.37.9: accessibilityPhotoLabel 拆解 (子串 rating/selected 走 Copy, 内部拼接)
//

import Foundation

extension Copy {
    // MARK: - V6.22.2 (P2 #8): VoiceOver / a11y 标签
    static let accessibilitySelected = String(localized: "accessibilitySelected", defaultValue: "已选中")
    static let accessibilityUnselected = String(localized: "accessibilityUnselected", defaultValue: "未选中")
    // V6.37.9: accessibilityPhotoLabel 拆解 — 子串 (rating/selected suffix) 走 Copy
    //   原 '\\(filename)\\(ratingText)\\(stateText)' 子串硬编码, zh-Hant 不能改 word order
    //   现在 rating/selected 各走 Copy key, 内部拼接
    static func accessibilityPhotoLabel(_ filename: String, rating: Int, selected: Bool) -> String {
        var result = filename
        if rating > 0 {
            result += String.localizedStringWithFormat(String(localized: "accessibilityRatingSuffix", defaultValue: "，%lld 星"), rating)
        }
        if selected {
            result += String(localized: "accessibilitySelectedSuffix", defaultValue: "，已选中")
        }
        return result
    }
    // V6.122 (a11y P0-a): PhotoGridView 整体 + Loading 状态 a11y
    //   VoiceOver 用户进入 grid 时能听到 "图片网格, 显示 N 张照片" / "加载中"
    //   跟 V6.22.2 (P2 #8) a11y 段同 pattern, 走 i18n
    static let a11yGridLabel = String(localized: "a11yGridLabel", defaultValue: "图片网格")
    static func a11yGridPhotoCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11yGridPhotoCount", defaultValue: "显示 %lld 张照片"), count)
    }
    static let a11yGridLoading = String(localized: "a11yGridLoading", defaultValue: "加载中, 请稍候")
    // V6.123 (R-13 a11y P0-b): DetailView 整体 + TagChip + 重命名/删除 button a11y
    //   跟 V6.122 P0-a 同 pattern, 走 i18n
    static let a11yDetailLabel = String(localized: "a11yDetailLabel", defaultValue: "图片详情")
    static func a11yTagChip(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "a11yTagChip", defaultValue: "标签 %@, 点击删除"), name)
    }
    static let a11yRenamePhoto = String(localized: "a11yRenamePhoto", defaultValue: "重命名当前照片")
    static let a11yDeletePhoto = String(localized: "a11yDeletePhoto", defaultValue: "删除当前照片, 可撤销")
    // V6.123 (R-13 a11y P0-b): TagChip remove button 提示
    static let a11yTagChipRemoveHint = String(localized: "a11yTagChipRemoveHint", defaultValue: "从当前照片移除此标签")
    // V6.124 (R-13 a11y P0-c): ContentView 整体 a11y
    //   跟 V6.122 P0-a / V6.123 P0-b 同 pattern
    //   .accessibilityLabel("图库") 提供 app-level landmark, 跟 .navigationTitle(model.grid.currentViewTitle) 配合
    //   VoiceOver 进 app 朗读 "图库, 全部, 标题" 1 次
    static let a11yAppLabel = String(localized: "a11yAppLabel", defaultValue: "图库")
    // V6.125 (R-13 a11y P1): SidebarView / ImmersivePhotoView / MainLayoutView 整体 a11y
    //   跟 P0 段同 pattern, 走 i18n
    //   SidebarView 5 section 中 N 个展开, 动态算
    static let a11ySidebarLabel = String(localized: "a11ySidebarLabel", defaultValue: "侧栏")
    static func a11ySidebarSectionCount(_ expanded: Int, total: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11ySidebarSectionCount", defaultValue: "%lld / %lld 段展开"), expanded, total)
    }
    static let a11yImmersiveLabel = String(localized: "a11yImmersiveLabel", defaultValue: "图片沉浸视图")
    static let a11yImmersivePrevHint = String(localized: "a11yImmersivePrevHint", defaultValue: "显示上一张")
    static let a11yImmersiveNextHint = String(localized: "a11yImmersiveNextHint", defaultValue: "显示下一张")
    static let a11yLayoutLabel = String(localized: "a11yLayoutLabel", defaultValue: "三列布局: 侧栏 + 主网格 + 详情")
    // V6.126 (R-13 a11y P2 i18n 收口): MainSplitView 25 个 toolbar a11y 字面量 → Copy
    //   MainSplitView 早于 V6.22.2 (i18n 规范) 写了 30 个 a11y 字面量
    //   P2-8 — 30 字面量统一走 Copy, 跟 V6.22.2 之后模式一致
    //   跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c / V6.125 P1 i18n 收口同 pattern
    static let a11yToolbarSidebar = String(localized: "a11yToolbarSidebar", defaultValue: "边栏")
    static let a11yToolbarBack = String(localized: "a11yToolbarBack", defaultValue: "后退")
    static let a11yToolbarBackHint = String(localized: "a11yToolbarBackHint", defaultValue: "返回上一个 sidebar section")
    static let a11yToolbarForward = String(localized: "a11yToolbarForward", defaultValue: "前进")
    static let a11yToolbarForwardHint = String(localized: "a11yToolbarForwardHint", defaultValue: "前进到下一个 sidebar section")
    static let a11yToolbarExport = String(localized: "a11yToolbarExport", defaultValue: "导出")
    static let a11yToolbarDelete = String(localized: "a11yToolbarDelete", defaultValue: "删除")
    static let a11yToolbarPreview = String(localized: "a11yToolbarPreview", defaultValue: "预览")
    static let a11yToolbarFilter = String(localized: "a11yToolbarFilter", defaultValue: "筛选")
    static let a11yToolbarSort = String(localized: "a11yToolbarSort", defaultValue: "排序")
    static let a11yToolbarSortOptions = String(localized: "a11yToolbarSortOptions", defaultValue: "排序选项")
    static let a11yToolbarView = String(localized: "a11yToolbarView", defaultValue: "视图")
    static let a11yToolbarZoomOut = String(localized: "a11yToolbarZoomOut", defaultValue: "缩小缩略图")
    static let a11yToolbarZoomOutHint = String(localized: "a11yToolbarZoomOutHint", defaultValue: "减小缩略图尺寸")
    static let a11yToolbarZoomIn = String(localized: "a11yToolbarZoomIn", defaultValue: "放大缩略图")
    static let a11yToolbarZoomInHint = String(localized: "a11yToolbarZoomInHint", defaultValue: "增大缩略图尺寸")
    static let a11yToolbarThumbnailSize = String(localized: "a11yToolbarThumbnailSize", defaultValue: "缩略图大小")
    static let a11yToolbarShare = String(localized: "a11yToolbarShare", defaultValue: "分享")
    static let a11yToolbarFavorite = String(localized: "a11yToolbarFavorite", defaultValue: "收藏")
    static let a11yToolbarCancelImport = String(localized: "a11yToolbarCancelImport", defaultValue: "取消导入")
    static let a11yToolbarImport = String(localized: "a11yToolbarImport", defaultValue: "导入")
    static let a11yToolbarMore = String(localized: "a11yToolbarMore", defaultValue: "更多")
    static let a11yToolbarImportProgress = String(localized: "a11yToolbarImportProgress", defaultValue: "导入进度")
    static let a11yToolbarHideSidebar = String(localized: "a11yToolbarHideSidebar", defaultValue: "隐藏 sidebar")
    static let a11yToolbarShowSidebar = String(localized: "a11yToolbarShowSidebar", defaultValue: "显示 sidebar")
    // V6.126 (R-13 a11y P2): PhotoThumbnailView 1 cell hint 字面量 → Copy
    //   之前: "双击进入大图, ⌘+点击多选" hardcoded — V6.95.53 P3 a11y 5 改用 .combine 后
    //   实际是 cell 整组 label/hint, hint 仍字面量
    static let a11yThumbnailCellHint = String(localized: "a11yThumbnailCellHint", defaultValue: "双击进入大图, ⌘+点击多选")
    // V6.126 (R-13 a11y P2): SidebarSectionHeader 4 字面量 → Copy
    //   跟 DateSectionHeader 段头 a11y value 增强同 pattern — Photos 真版范式
    //   Label = name, Value = state (展开/折叠), Hint = tap action
    //   之前: 4 字面量 hardcoded (V6.95.5.4 P3-1 加)
    static let a11ySectionExpanded = String(localized: "a11ySectionExpanded", defaultValue: "已展开")
    static let a11ySectionCollapsed = String(localized: "a11ySectionCollapsed", defaultValue: "已折叠")
    static let a11ySectionExpandHint = String(localized: "a11ySectionExpandHint", defaultValue: "点击折叠")
    static let a11ySectionCollapseHint = String(localized: "a11ySectionCollapseHint", defaultValue: "点击展开")
    // V6.126 (R-13 a11y P2): DateSectionHeader 折叠/展开 value 增强 (P2-11)
    //   之前: hint 已经有 isCollapsed 状态 (Copy.dateSectionCollapse / Expand)
    //   现在: 加 .accessibilityValue 朗读当前状态 (复用 SidebarSectionHeader Copy)
    //   Photos 真版 a11y 范式: label = 名字, value = 状态, hint = tap 动作 — 3 维度分开
    //   跟 SidebarSectionHeader 走相同 a11y 字符串 (a11ySectionExpanded / Collapsed)
    //   不加新 key — 复用 P2-10 加的 2 个 Copy
    // V6.126 (R-13 a11y P2): ToastView undo button label/hint 增强 (P2-12)
    //   之前: Text(Copy.undo) = "撤销", button 自身 0 a11y (走 .contain 内部朗读)
    //   现在: undo button 加 .accessibilityLabel + .accessibilityHint — 跟 V6.123 P0-b DetailView 模式一致
    //   P2-12 V6.121 原计划"听到撤销 删除", 但 toast message 来自 caller 各种场景, 没法静态拼"撤销 删除"
    //   改为: undo button label = "撤销操作", hint = "点按触发撤销, 之后 toast 自动消失"
    static let a11yToastUndoButton = String(localized: "a11yToastUndoButton", defaultValue: "撤销操作")
    static let a11yToastUndoButtonHint = String(localized: "a11yToastUndoButtonHint", defaultValue: "点按触发撤销, 之后 toast 自动消失")
    // V6.95.16 (V-5 T9): 段头折叠/展开 tooltip
    //   鼠标 hover 段头显示 "点击折叠此段" / "点击展开此段"
    //   Photos Days 视图真版: 段头可点, 视觉提示折叠动作
    static let dateSectionCollapse = String(localized: "dateSectionCollapse", defaultValue: "点击折叠此段")
    static let dateSectionExpand = String(localized: "dateSectionExpand", defaultValue: "点击展开此段")

    // MARK: - 视图模式 (V5.50-4 扩展——菜单用全名，区别于设置面板的 "网格" 简称)
    static let viewModeGridFull = String(localized: "viewModeGridFull", defaultValue: "缩略图视图")
    static let viewModeListFull = String(localized: "viewModeListFull", defaultValue: "列表视图")
    static let viewModeTimelineFull = String(localized: "viewModeTimelineFull", defaultValue: "时间线视图")

    // MARK: - 应用菜单 (V5.50-4 扩展)
    static let quickLook = String(localized: "quickLook", defaultValue: "快速查看")
    static let previousPhoto = String(localized: "previousPhoto", defaultValue: "上一张")
    static let nextPhoto = String(localized: "nextPhoto", defaultValue: "下一张")
    static let clearMenu = String(localized: "clearMenu", defaultValue: "清空菜单")
    static let noRecentFiles = String(localized: "noRecentFiles", defaultValue: "无最近文件")
    static func recentFile(index: Int, filename: String) -> String { String.localizedStringWithFormat(String(localized: "recentFile", defaultValue: "%lld. %@"), index, filename) }

    // MARK: - Confirm 按钮 (V5.50-4 扩展)
    static let empty = String(localized: "empty", defaultValue: "清空")
    static let skipAll = String(localized: "skipAll", defaultValue: "全部跳过（保留现有）")
    static let importAll = String(localized: "importAll", defaultValue: "全部导入（可能重复）")
    static let deleteConfirmTitle = String(localized: "deleteConfirmTitle", defaultValue: "确定要删除这张图片吗？")
    // V6.09: alert title 入库——之前 DetailView:126 hardcoded
    static let renamePhotoTitle = String(localized: "renamePhotoTitle", defaultValue: "重命名")

    // MARK: - 输入框 (V5.50-4 扩展)
    static let tagNamePlaceholder = String(localized: "tagNamePlaceholder", defaultValue: "标签名称")
    // V6.11: DetailView:127 新文件名 placeholder 入库
    static let newFileNamePlaceholder = String(localized: "newFileNamePlaceholder", defaultValue: "新文件名")
    // V6.11: DetailView:395 .help 文案入库
    static let addTag = String(localized: "addTag", defaultValue: "添加标签")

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
    /// NSToolbar accessibility label + tooltip (与 Copy.quickLook / Copy.delete 共用)
    static let toolbarToggleSidebar = String(localized: "toolbarToggleSidebar", defaultValue: "切换侧边栏")
    static let toolbarExport = String(localized: "toolbarExport", defaultValue: "导出")
    static let toolbarImport = String(localized: "toolbarImport", defaultValue: "导入")
    // V6.24 (P0 #3): 工具栏快捷键提示 — hover 时显示 "导入 (⌘O)" 风格, 跟 Photos.app 范式一致
    //   之前 tooltip 只显示按钮名, 不显示快捷键, Power user 永远记不得快捷键, 新用户不知道有快捷键
    //   现在所有 toolbar item 走统一 helper: tooltip = "label\n(快捷键)"
    static let toolbarShortcutImport = "⌘O"
    static let toolbarShortcutDelete = "⌘⌫"
    static let toolbarShortcutQuickLook = "⌘Y"
    // V6.58 (audit P1.7): ⌃⌘S 跟 ⌘⇧S (sort) 撞 's' 字面冲突, 改用 ⌘\
    static let toolbarShortcutToggleSidebar = "⌘\\"
    static let layoutMode = String(localized: "layoutMode", defaultValue: "布局模式")
    static let thumbnailSize = String(localized: "thumbnailSize", defaultValue: "缩略图大小")
    static let sort = String(localized: "sort", defaultValue: "排序")
    static let filter = String(localized: "filter", defaultValue: "筛选")
    /// NSToolbar 搜索 (NSSearchToolbarItem)
    static let search = String(localized: "search", defaultValue: "搜索")
    static let searchHint = String(localized: "searchHint", defaultValue: "搜索照片、标签、笔记")
    static let searchPlaceholder = String(localized: "searchPlaceholder", defaultValue: "搜索照片、标签…")
    /// V6.74.4: 清空最近搜索 — .searchSuggestions 末尾 button
    static let clearRecentSearches = String(localized: "clearRecentSearches", defaultValue: "清空最近搜索")
    /// 筛选 badge——"筛选 (3)" 表示激活 3 个筛选条件
    static func filterWithCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "filterWithCount", defaultValue: "筛选 (%lld)"), count) }

    // MARK: - 上下文菜单 / 详情面板 (V5.50-8 扩展)
    /// 移动 / 文件夹 / 标签
    static let removeFromFolder = String(localized: "removeFromFolder", defaultValue: "移出文件夹")
    static let moveToFolder = String(localized: "moveToFolder", defaultValue: "移动到文件夹")
    static let manageTags = String(localized: "manageTags", defaultValue: "管理标签")
    static let addTagAction = String(localized: "addTagAction", defaultValue: "加标签")
    static let deleteTag = String(localized: "deleteTag", defaultValue: "删除标签")
    static let deleteFolder = String(localized: "deleteFolder", defaultValue: "删除文件夹")
    /// 通用 action label
    static let copyAction = String(localized: "copyAction", defaultValue: "复制")
    static let revealInFinder = String(localized: "revealInFinder", defaultValue: "在 Finder 中显示")
    /// 评分——分组标题
    static let ratingCategory = String(localized: "ratingCategory", defaultValue: "评分")
    /// 评分——"N 星" 标签
    static func ratingStars(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "ratingStars", defaultValue: "%lld 星"), n) }
    /// 多选 / 回收站 / 重复图
    static let cancelMultiSelect = String(localized: "cancelMultiSelect", defaultValue: "取消多选 (Esc)")
    static let restoreSelected = String(localized: "restoreSelected", defaultValue: "恢复选中")
    static let permanentlyDeleteSelected = String(localized: "permanentlyDeleteSelected", defaultValue: "永久删除选中")
    /// "清空回收站"——区别于 Copy.empty = "清空" (按钮短名)
    static let emptyRecycleBinAction = String(localized: "emptyRecycleBinAction", defaultValue: "清空回收站")
    static let keepNewestPerGroup = String(localized: "keepNewestPerGroup", defaultValue: "保留每组最新")
    // MARK: - V6.08: 详情面板错误 toast
    /// 文件重命名失败 (DetailView.renamePhoto 磁盘 moveItem 失败)
    static func renameFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "renameFailed", defaultValue: "重命名失败：%@"), filename) }
    /// V6.95.0: 重命名遇到同名文件 (DetailView.renamePhoto 目标已存在)
    static func renameTargetExists(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "renameTargetExists", defaultValue: "重命名失败：%@ 已存在"), filename) }

    // MARK: - P4.2: 批量重命名
    /// File 菜单项 + mini toolbar 按钮共用
    static let batchRenameTitle = String(localized: "batchRenameTitle", defaultValue: "批量重命名")
    /// Sheet 模板输入框 placeholder
    static let batchRenameTemplatePlaceholder = String(localized: "batchRenameTemplatePlaceholder", defaultValue: "photo_{n:3}")
    /// Sheet 标题 — "重命名 N 张照片" (printf 插值, 见 [[swift-stringlocalized-pitfalls]])
    static func batchRenameSheetTitle(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "batchRenameSheetTitle", defaultValue: "重命名 %lld 张照片"), count) }
    /// Sheet preview 尾巴 — "等 N 个" (前 3 张之外的提示)
    static func batchRenamePreviewSuffix(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "batchRenamePreviewSuffix", defaultValue: "等 %lld 个"), count) }
    /// Sheet 模板语法提示
    static let batchRenameTokenHint = String(localized: "batchRenameTokenHint", defaultValue: "可用占位符：{n} 序列号 · {n:N} 零填充 · {originalName} 原文件名")
    /// Apply 按钮
    static let apply = String(localized: "apply", defaultValue: "应用")

    // MARK: - P4.1.1: 智能文件夹
    /// Sheet 标题
    static let smartFolderSheetTitle = String(localized: "smartFolderSheetTitle", defaultValue: "新建智能文件夹")
    /// Name 字段 placeholder
    static let smartFolderNamePlaceholder = String(localized: "smartFolderNamePlaceholder", defaultValue: "智能文件夹名")
    /// Section: 图标
    static let smartFolderIconSection = String(localized: "smartFolderIconSection", defaultValue: "图标")
    /// Section: 筛选条件 (跟 V6.14.3 printf 插值, 见 [[swift-stringlocalized-pitfalls]])
    static let smartFolderFilterSection = String(localized: "smartFolderFilterSection", defaultValue: "筛选条件")
    static let smartFolderEmptyFilterHint = String(localized: "smartFolderEmptyFilterHint", defaultValue: "当前工具栏无筛选条件 (智能文件夹将匹配全部图库照片)")
    /// currentViewTitle fallback (smart folder 已删, 但 sidebarSelection 还在)
    static let smartFolderFallback = String(localized: "smartFolderFallback", defaultValue: "智能文件夹")

}
