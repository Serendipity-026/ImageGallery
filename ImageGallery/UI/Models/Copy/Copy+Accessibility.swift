//
//  Copy+Accessibility.swift
//  ImageGallery
//
//  Accessibility and toolbar copy used by VoiceOver, labels, hints, and help text.
//

import Foundation

extension Copy {
    // MARK: - VoiceOver / a11y 标签
    static let accessibilitySelected = String(localized: "accessibilitySelected", defaultValue: "已选中")
    static let accessibilityUnselected = String(localized: "accessibilityUnselected", defaultValue: "未选中")
    static let a11yPhotoFavorite = String(localized: "a11yPhotoFavorite", defaultValue: "已收藏")
    static let a11yPhotoNotFavorite = String(localized: "a11yPhotoNotFavorite", defaultValue: "未收藏")
    static let a11yPhotoUnavailable = String(localized: "a11yPhotoUnavailable", defaultValue: "原片不可用")
    static let a11yPhotoKeyboardFocused = String(localized: "a11yPhotoKeyboardFocused", defaultValue: "键盘焦点")
    static let a11yFilterPanel = String(localized: "a11yFilterPanel", defaultValue: "筛选面板")
    static let a11yOpenPhotoHint = String(localized: "a11yOpenPhotoHint", defaultValue: "按 Return、空格或双击打开照片")
    static let a11yPhotoList = String(localized: "a11yPhotoList", defaultValue: "照片列表")
    static let a11yBatchRenamePanel = String(localized: "a11yBatchRenamePanel", defaultValue: "批量重命名面板")
    static let a11yKeyboardShortcuts = String(localized: "a11yKeyboardShortcuts", defaultValue: "键盘快捷键")
    static let a11yMarkupEditor = String(localized: "a11yMarkupEditor", defaultValue: "标注编辑")
    static let a11yCreateSmartFolder = String(localized: "a11yCreateSmartFolder", defaultValue: "创建智能文件夹")
    static let markupUndoLastStroke = String(localized: "markupUndoLastStroke", defaultValue: "撤销最后一笔")
    static let markupStrokeWidth = String(localized: "markupStrokeWidth", defaultValue: "笔触粗细")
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

    static let a11yGridLabel = String(localized: "a11yGridLabel", defaultValue: "图片网格")
    static func a11yGridPhotoCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11yGridPhotoCount", defaultValue: "显示 %lld 张照片"), count)
    }
    static let a11yGridLoading = String(localized: "a11yGridLoading", defaultValue: "加载中, 请稍候")
    static let a11yRenamePhoto = String(localized: "a11yRenamePhoto", defaultValue: "重命名当前照片")
    static let a11yDeletePhoto = String(localized: "a11yDeletePhoto", defaultValue: "删除当前照片, 可撤销")
    static let a11yAppLabel = String(localized: "a11yAppLabel", defaultValue: "图库")
    static let a11ySidebarLabel = String(localized: "a11ySidebarLabel", defaultValue: "侧栏")
    static func a11ySidebarSectionCount(_ expanded: Int, total: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11ySidebarSectionCount", defaultValue: "%lld / %lld 段展开"), expanded, total)
    }
    static let a11yImmersiveLabel = String(localized: "a11yImmersiveLabel", defaultValue: "图片沉浸视图")
    static let a11yImmersivePrevHint = String(localized: "a11yImmersivePrevHint", defaultValue: "显示上一张")
    static let a11yImmersiveNextHint = String(localized: "a11yImmersiveNextHint", defaultValue: "显示下一张")
    static let a11yViewerFilmstripHide = String(localized: "a11yViewerFilmstripHide", defaultValue: "隐藏胶片带")
    static let viewerFilmstripHide = String(localized: "viewerFilmstripHide", defaultValue: "隐藏胶片带（T）")
    static let viewerFilmstripShow = String(localized: "viewerFilmstripShow", defaultValue: "显示胶片带（T）")
    static let viewerFilmstrip = String(localized: "viewerFilmstrip", defaultValue: "照片胶片带")
    static let viewerFilmstripShortcut = String(localized: "viewerFilmstripShortcut", defaultValue: "按 T 显示或隐藏胶片带")
    static let viewerFilmstripExpandHint = String(localized: "viewerFilmstripExpandHint", defaultValue: "按住 Shift 临时放大胶片带")
    static let viewerFilmstripThumbnailHint = String(localized: "viewerFilmstripThumbnailHint", defaultValue: "点击查看这张照片")
    static let a11yDeleteAlbumFolder = String(localized: "a11yDeleteAlbumFolder", defaultValue: "删除相簿文件夹")
    static func a11yViewerPhotoChanged(_ filename: String, current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "a11yViewerPhotoChanged", defaultValue: "%@，第 %lld 张，共 %lld 张"),
            filename,
            current,
            total
        )
    }
    static func a11yViewerCurrentPosition(current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "a11yViewerCurrentPosition", defaultValue: "当前位置：第 %lld 张，共 %lld 张"),
            current,
            total
        )
    }
    static func a11yViewerFilmstripPreview(current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "a11yViewerFilmstripPreview", defaultValue: "松手切换至第 %lld 张，共 %lld 张"),
            current,
            total
        )
    }
    static func a11yLibraryHealthIssuesFound(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "a11yLibraryHealthIssuesFound", defaultValue: "图库健康检查完成，发现 %lld 个问题"),
            count
        )
    }

    // MARK: - Toolbar accessibility
    static let a11yToolbarSidebar = String(localized: "a11yToolbarSidebar", defaultValue: "边栏")
    static let a11yToolbarBack = String(localized: "a11yToolbarBack", defaultValue: "后退")
    static let a11yToolbarBackHint = String(localized: "a11yToolbarBackHint", defaultValue: "返回上一个 sidebar section")
    static let a11yToolbarForward = String(localized: "a11yToolbarForward", defaultValue: "前进")
    static let a11yToolbarForwardHint = String(localized: "a11yToolbarForwardHint", defaultValue: "前进到下一个 sidebar section")
    static let a11yToolbarExport = String(localized: "a11yToolbarExport", defaultValue: "导出")
    static let a11yToolbarDelete = String(localized: "a11yToolbarDelete", defaultValue: "删除")
    static let a11yToolbarPreview = String(localized: "a11yToolbarPreview", defaultValue: "预览")
    static let a11yToolbarFilter = String(localized: "a11yToolbarFilter", defaultValue: "筛选")
    static let a11yToolbarNoActiveFilters = String(localized: "a11yToolbarNoActiveFilters", defaultValue: "未应用筛选条件")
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

    // MARK: - Thumbnail and section accessibility
    static let a11yThumbnailCellHint = String(localized: "a11yThumbnailCellHint", defaultValue: "按下进入大图，⌘+点击多选")
    static let a11ySectionExpanded = String(localized: "a11ySectionExpanded", defaultValue: "已展开")
    static let a11ySectionCollapsed = String(localized: "a11ySectionCollapsed", defaultValue: "已折叠")
    static let a11ySectionExpandHint = String(localized: "a11ySectionExpandHint", defaultValue: "点击折叠")
    static let a11ySectionCollapseHint = String(localized: "a11ySectionCollapseHint", defaultValue: "点击展开")

    // MARK: - Toast and section help
    static let a11yToastUndoButton = String(localized: "a11yToastUndoButton", defaultValue: "撤销操作")
    static let a11yToastUndoButtonHint = String(localized: "a11yToastUndoButtonHint", defaultValue: "点按触发撤销, 之后 toast 自动消失")
    static let dateSectionCollapse = String(localized: "dateSectionCollapse", defaultValue: "点击折叠此段")
    static let dateSectionExpand = String(localized: "dateSectionExpand", defaultValue: "点击展开此段")

    // MARK: - Toolbar labels and help
    static let toolbarShareLabel = String(localized: "toolbarShareLabel", defaultValue: "分享")
    static let toolbarShareHelp = String(localized: "toolbarShareHelp", defaultValue: "分享选中照片 (⌘⇧E)")
    static let toolbarFavoriteLabel = String(localized: "toolbarFavoriteLabel", defaultValue: "收藏")
    static let toolbarFavoriteHelp = String(localized: "toolbarFavoriteHelp", defaultValue: "收藏或取消收藏所选照片")
    static let toolbarCancelImportLabel = String(localized: "toolbarCancelImportLabel", defaultValue: "取消导入")
    static let toolbarCancelImportHelp = String(localized: "toolbarCancelImportHelp", defaultValue: "取消导入 (⌘.)")
    static let toolbarImportLabel = String(localized: "toolbarImportLabel", defaultValue: "导入")
    static let toolbarImportHelp = String(localized: "toolbarImportHelp", defaultValue: "导入 (⌘O)")
    static let toolbarRotateLeftLabel = String(localized: "toolbarRotateLeftLabel", defaultValue: "向左旋转")
    static let toolbarRotateRightLabel = String(localized: "toolbarRotateRightLabel", defaultValue: "向右旋转")
    static let toolbarMarkupLabel = String(localized: "toolbarMarkupLabel", defaultValue: "标注…")
    static let toolbarMoreLabel = String(localized: "toolbarMoreLabel", defaultValue: "更多")
    static let viewerToolbarBackLabel = String(localized: "viewerToolbarBackLabel", defaultValue: "返回图库")
    static let viewerToolbarRotateLabel = String(localized: "viewerToolbarRotateLabel", defaultValue: "旋转")
    static let toolbarSelectionRequired = String(localized: "toolbarSelectionRequired", defaultValue: "请先选择一张或多张照片")
    static let toolbarMoveToRecycleBin = String(localized: "toolbarMoveToRecycleBin", defaultValue: "移到最近删除")
    static let toolbarMoveSelectionToRecycleBinHelp = String(localized: "toolbarMoveSelectionToRecycleBinHelp", defaultValue: "将选中的照片移到最近删除")
    static let emptyGridHint = String(localized: "emptyGridHint", defaultValue: "拖入图片或调整筛选条件")
    static let toolbarExportLabel = String(localized: "toolbarExportLabel", defaultValue: "导出")
    static let toolbarDeleteLabel = String(localized: "toolbarDeleteLabel", defaultValue: "删除")
    static let toolbarPreviewLabel = String(localized: "toolbarPreviewLabel", defaultValue: "预览")
    static let toolbarBackLabel = String(localized: "toolbarBackLabel", defaultValue: "后退")
    static let toolbarBackHelp = String(localized: "toolbarBackHelp", defaultValue: "后退 (⌘[)")
    static let toolbarForwardLabel = String(localized: "toolbarForwardLabel", defaultValue: "前进")
    static let toolbarForwardHelp = String(localized: "toolbarForwardHelp", defaultValue: "前进 (⌘])")
    static let toolbarFilterLabel = String(localized: "toolbarFilterLabel", defaultValue: "筛选")
    static let toolbarSortLabel = String(localized: "toolbarSortLabel", defaultValue: "排序")
    static let toolbarSortHelp = String(localized: "toolbarSortHelp", defaultValue: "排序 (⇧⌘S 切换方向)")
    static func sortHelp(_ current: String) -> String {
        String.localizedStringWithFormat(
            String(localized: "sortHelp", defaultValue: "排序：%@ (⇧⌘S 切换方向)"),
            current
        )
    }
    static let toolbarViewModeHelp = String(localized: "toolbarViewModeHelp", defaultValue: "视图模式")
    static let thumbnailDensityHelp = String(localized: "thumbnailDensityHelp", defaultValue: "缩略图大小")

    // MARK: - Photo detail toolbar
    static let toolbarZoomHelp = String(localized: "toolbarZoomHelp", defaultValue: "缩放 (⌘+ / ⌘- / Z / 双击)")
    static let toolbarRatingHelp = String(localized: "toolbarRatingHelp", defaultValue: "评分 (0-5)")
    static let toolbarRevealInFinderLabel = String(localized: "toolbarRevealInFinderLabel", defaultValue: "在 Finder 中显示")
    static let toolbarRevealInFinderHelp = String(localized: "toolbarRevealInFinderHelp", defaultValue: "在 Finder 中显示原文件")
    static let toolbarInspectorLabel = String(localized: "toolbarInspectorLabel", defaultValue: "详情")
    static let toolbarInspectorHelpPhoto = String(localized: "toolbarInspectorHelpPhoto", defaultValue: "显示 / 隐藏详情面板 (I)")
    static let a11yViewerInspectorShown = String(localized: "a11yViewerInspectorShown", defaultValue: "详情已显示")
    static let a11yViewerInspectorHidden = String(localized: "a11yViewerInspectorHidden", defaultValue: "详情已隐藏")
    static let toolbarCloseLabelPhoto = String(localized: "toolbarCloseLabelPhoto", defaultValue: "关闭")
    static let immersivePhotoPlaceholder = String(localized: "immersivePhotoPlaceholder", defaultValue: "Photo")
    static let toolbarRatingClear = String(localized: "toolbarRatingClear", defaultValue: "清除评分")
    static let toolbarMergeDuplicates = String(localized: "toolbarMergeDuplicates", defaultValue: "合并")
    static let toolbarMergeDuplicatesHelp = String(localized: "toolbarMergeDuplicatesHelp", defaultValue: "保留每组最新一张, 其余移到回收站")
    static let toolbarCloseHelpPhoto = String(localized: "toolbarCloseHelpPhoto", defaultValue: "关闭大图 (⌘W / Esc)")
    static let zoomPopoverActualSize = String(localized: "zoomPopoverActualSize", defaultValue: "Preview 1:1")
    static let zoomPopoverFit = String(localized: "zoomPopoverFit", defaultValue: "Fit")
    static let zoomPopoverZoomIn = String(localized: "zoomPopoverZoomIn", defaultValue: "放大")
    static let zoomPopoverZoomOut = String(localized: "zoomPopoverZoomOut", defaultValue: "缩小")
    static let zoomPopoverTitle = String(localized: "zoomPopoverTitle", defaultValue: "缩放")
}
