//
//  Copy+Accessibility.swift
//  ImageGallery
//
//  V6.144.1: 抽 Copy a11y 段 → Copy+Accessibility.swift
//    V6.22.2 (P2 #8) VoiceOver / a11y 标签起点 (30 个 a11y 字面量统一走 i18n)
//    V6.37.9 accessibilityPhotoLabel 拆解 (子串 rating/selected 走 Copy, 内部拼接)
//    之前在 Copy+UI.swift (跟 V5.50-4 视图模式/菜单/Confirm/输入框 + V5.50-5 排序 + V5.50-6 View 菜单 + V5.50-7 工具栏 + V5.50-8 上下文菜单 + V6.08 详情错误 toast + P4.2 批量重命名 + P4.1.1 智能文件夹 同 file)
//    抽出理由: a11y 字面量 110 行独立成 file — 单一职责 (accessibility 标签 vs 视图 UI 文案), 跟 V6.144.2-4 拆 主题 ext file 同范式
//    范式: enum Copy extension (跟 V6.41 Copy+Core / V6.41.1 Copy+UI 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.accessibilityXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - VoiceOver / a11y 标签 — AccessibilityXxxModifier / .accessibilityLabel() / .accessibilityValue() 调用方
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

    // V6.261.1 (P2 #14 toolbar i18n 收口): toolbar Label / help 文案走 Copy
    //   之前: 24 处 inline 中文字面量 (15 Label + 9 help) 散在 5 个 file
    //   V6.126 收过一批 a11yToolbarXxx, 但 Label 视觉文案 + help tooltip 漏
    //   改: 加 24 个新 key, 全部走 Copy 字典
    //   0 视觉变化 (defaultValue 跟原字面量一致), 0 业务代码改动
    static let toolbarShareLabel = String(localized: "toolbarShareLabel", defaultValue: "分享")
    static let toolbarShareHelp = String(localized: "toolbarShareHelp", defaultValue: "分享选中照片 (⌘⇧E)")
    static let toolbarFavoriteLabel = String(localized: "toolbarFavoriteLabel", defaultValue: "收藏")
    static let toolbarFavoriteHelp = String(localized: "toolbarFavoriteHelp", defaultValue: "收藏选中照片 (评分 5)")
    static let toolbarCancelImportLabel = String(localized: "toolbarCancelImportLabel", defaultValue: "取消导入")
    static let toolbarCancelImportHelp = String(localized: "toolbarCancelImportHelp", defaultValue: "取消导入 (⌘.)")
    static let toolbarImportLabel = String(localized: "toolbarImportLabel", defaultValue: "导入")
    static let toolbarImportHelp = String(localized: "toolbarImportHelp", defaultValue: "导入 (⌘O)")
    static let toolbarRotateLeftLabel = String(localized: "toolbarRotateLeftLabel", defaultValue: "向左旋转")
    static let toolbarRotateRightLabel = String(localized: "toolbarRotateRightLabel", defaultValue: "向右旋转")
    static let toolbarMarkupLabel = String(localized: "toolbarMarkupLabel", defaultValue: "标注…")
    static let toolbarMoreLabel = String(localized: "toolbarMoreLabel", defaultValue: "更多")
    static let toolbarMoreHelp = String(localized: "toolbarMoreHelp", defaultValue: "更多操作")
    static let toolbarExportLabel = String(localized: "toolbarExportLabel", defaultValue: "导出")
    static let toolbarDeleteLabel = String(localized: "toolbarDeleteLabel", defaultValue: "删除")
    // V6.459.9.15 revert (2026-07-07): 取消 P1 T2 选中态 toolbar 切换
    //   toolbarDeleteHelp / a11yCancelSelection 仅 selectionToolbarContent 使用, 删后 dead code 一并清理
    static let toolbarPreviewLabel = String(localized: "toolbarPreviewLabel", defaultValue: "预览")
    static let toolbarBackLabel = String(localized: "toolbarBackLabel", defaultValue: "后退")
    static let toolbarBackHelp = String(localized: "toolbarBackHelp", defaultValue: "后退 (⌘[)")
    static let toolbarForwardLabel = String(localized: "toolbarForwardLabel", defaultValue: "前进")
    static let toolbarForwardHelp = String(localized: "toolbarForwardHelp", defaultValue: "前进 (⌘])")
    static let toolbarFilterLabel = String(localized: "toolbarFilterLabel", defaultValue: "筛选")
    static let toolbarSortLabel = String(localized: "toolbarSortLabel", defaultValue: "排序")
    static let toolbarSortHelp = String(localized: "toolbarSortHelp", defaultValue: "排序 (⇧⌘S 切换方向)")
    static let toolbarViewModeHelp = String(localized: "toolbarViewModeHelp", defaultValue: "视图模式")

    // MARK: - V6.448 大图 toolbar (PhotoDetailToolbarView)
    static let toolbarZoomHelp = String(localized: "toolbarZoomHelp", defaultValue: "缩放 (⌘+ / ⌘- / ⌘0 / Z / 双击)")
    static let toolbarRatingHelp = String(localized: "toolbarRatingHelp", defaultValue: "评分 (0-5)")
    static let toolbarRevealInFinderLabel = String(localized: "toolbarRevealInFinderLabel", defaultValue: "在 Finder 中显示")
    static let toolbarRevealInFinderHelp = String(localized: "toolbarRevealInFinderHelp", defaultValue: "在 Finder 中显示原文件")
    static let toolbarInspectorLabel = String(localized: "toolbarInspectorLabel", defaultValue: "详情")
    static let toolbarInspectorHelpPhoto = String(localized: "toolbarInspectorHelpPhoto", defaultValue: "显示 / 隐藏详情面板 (I)")
    static let toolbarCloseLabelPhoto = String(localized: "toolbarCloseLabelPhoto", defaultValue: "关闭")
    // V6.166.33: 大图 filename 占位 (immersivePhoto 为 nil 时的兜底)
    static let immersivePhotoPlaceholder = String(localized: "immersivePhotoPlaceholder", defaultValue: "Photo")
    // V6.166.33.2: 评分 menu 清除项 (rating 0)
    static let toolbarRatingClear = String(localized: "toolbarRatingClear", defaultValue: "清除评分")
    // V6.459.9.2: 重复图 toolbar 合并按钮文案
    static let toolbarMergeDuplicates = String(localized: "toolbarMergeDuplicates", defaultValue: "合并")
    static let toolbarMergeDuplicatesHelp = String(localized: "toolbarMergeDuplicatesHelp", defaultValue: "保留每组最新一张, 其余移到回收站")
    static let toolbarCloseHelpPhoto = String(localized: "toolbarCloseHelpPhoto", defaultValue: "关闭大图 (⌘W / Esc)")
    static let zoomPopoverActualSize = String(localized: "zoomPopoverActualSize", defaultValue: "Actual Size (100%)")
    static let zoomPopoverFit = String(localized: "zoomPopoverFit", defaultValue: "Fit")
    static let zoomPopoverZoomIn = String(localized: "zoomPopoverZoomIn", defaultValue: "放大")
    static let zoomPopoverZoomOut = String(localized: "zoomPopoverZoomOut", defaultValue: "缩小")
    static let zoomPopoverTitle = String(localized: "zoomPopoverTitle", defaultValue: "缩放")
}
