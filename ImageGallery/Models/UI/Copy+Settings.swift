//
//  Copy+Settings.swift
//  ImageGallery
//
//  Copy enum Settings 微文案主 file — V6.136 收口
//    V6.41.2 (UI refactor): 从 Copy.swift 抽出 — 1 抽 560 行
//    V6.136 (i18n refactor): 14 个 MARK group 段中已抽 3 段到独立 file
//      - V6.136.1 → Copy+EmptyState.swift (V6.08 EmptyState 段, 74 行, 41 个 let/func)
//      - V6.136.2 → Copy+Storage.swift (V6.08 启动失败 + V6.12.15 + V6.12.18 段, 88 行)
//      - V6.136.3 → Copy+Models.swift (V6.37.1 模型枚举 displayName 段, 59 行, 35 个 let/func)
//    范式: enum Copy extension (跟 V6.41 Copy+Core / V6.41.1 Copy+UI 范式一致)
//    跟 V6.119-135 阶段跨 file extension 范式一致
//    0 业务逻辑改动, 0 调用方变化 (Copy.xxxxxx 直接访问 OK)
//
//  保留段 (8 个 MARK group, V6.37.2-9):
//   - V6.37.2: 详情面板 (DetailView 配对, 19 行)
//   - V6.37.3: Settings + Onboarding + 快捷键速查 (SettingsView 配对, 89 行, 65 个 let/func)
//   - V6.37.4: 侧栏 + 智能文件夹 (SidebarView 配对, 37 行)
//   - V6.37.5: 选中操作条 + Toast + 上下文菜单 (ActiveFiltersBar / ToastManager 配对, 15 行)
//   - V6.37.6: 筛选 popover (FilterPopover 配对, 12 行)
//   - V6.37.7: 网格/列表/时间线 + 日期分组 (PhotoGridView 配对, 16 行)
//   - V6.37.8: 空态 + 圈选提示 + 批量重命名 + TrashDetail hint (多个 view 配对, 14 行)
//   - V6.37.9: Models + ViewModels + Copy 自身修复收尾 (126 行, 36 个 let/func, 收口段)
//
//  关联字段:
//    - SwiftData @Model enum — Copy+Models.swift 配对
//    - DetailView — Copy.detailXxx
//    - SettingsView / OnboardingView / KeyboardShortcutsSheet — Copy+Storage.swift + 主 file V6.37.3
//    - ActiveFiltersBar / ToastManager / ContentViewModel — Copy+Storage.swift + 主 file V6.37.5
//    - FilterPopover — 主 file V6.37.6
//    - PhotoGridView — Copy+Models.swift (dateSection) + 主 file V6.37.7
//    - EmptyStateView / PhotoGridEmptyState — Copy+EmptyState.swift
//

import Foundation

extension Copy {


    // MARK: - V6.37.4: 侧栏 + 智能文件夹
    // SidebarRow — a11y label (含 %@)
    static func sidebarRowShowLabel(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "sidebarRowShowLabel", defaultValue: "显示 %@"), name)
    }
    // SidebarView — 智能文件夹 section 菜单 + 列表项
    static let sidebarNewSmartFolder = String(localized: "sidebarNewSmartFolder", defaultValue: "新建智能文件夹")
    static let sidebarCollapse = String(localized: "sidebarCollapse", defaultValue: "折叠")
    static let sidebarExpand = String(localized: "sidebarExpand", defaultValue: "展开")
    static let sidebarDeleteSmartFolder = String(localized: "sidebarDeleteSmartFolder", defaultValue: "删除智能文件夹")
    // SmartFolderCreateSheet — 4 维 filter 摘要 (含 %lld)
    static func smartFolderFolderCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderFolderCount", defaultValue: "%lld 文件夹"), count)
    }
    static func smartFolderTagCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderTagCount", defaultValue: "%lld 标签"), count)
    }
    static func smartFolderShapeCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderShapeCount", defaultValue: "%lld 形状"), count)
    }
    static func smartFolderMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderMinRating", defaultValue: "≥%lld 星"), rating)
    }
    // SmartFolder enum — 13 个 icon displayName
    static let smartFolderIconStar = String(localized: "smartFolderIconStar", defaultValue: "星标")
    static let smartFolderIconHeart = String(localized: "smartFolderIconHeart", defaultValue: "喜欢")
    static let smartFolderIconFlame = String(localized: "smartFolderIconFlame", defaultValue: "热门")
    static let smartFolderIconLeaf = String(localized: "smartFolderIconLeaf", defaultValue: "自然")
    static let smartFolderIconStarCircle = String(localized: "smartFolderIconStarCircle", defaultValue: "精选")
    static let smartFolderIconHeartCircle = String(localized: "smartFolderIconHeartCircle", defaultValue: "收藏")
    static let smartFolderIconBookmark = String(localized: "smartFolderIconBookmark", defaultValue: "书签")
    static let smartFolderIconTag = String(localized: "smartFolderIconTag", defaultValue: "标签")
    static let smartFolderIconFolder = String(localized: "smartFolderIconFolder", defaultValue: "文件夹")
    static let smartFolderIconPhotoStack = String(localized: "smartFolderIconPhotoStack", defaultValue: "相册")
    static let smartFolderIconSun = String(localized: "smartFolderIconSun", defaultValue: "明亮")
    static let smartFolderIconMoon = String(localized: "smartFolderIconMoon", defaultValue: "夜景")
    static let smartFolderIconSparkle = String(localized: "smartFolderIconSparkle", defaultValue: "精选集")

    // MARK: - V6.37.5: 选中操作条 + Toast + 上下文菜单
    // V6.71 (取消 ContextualSelectionBar): 删 11 个 miniToolbar* key — ContextualSelectionBar.swift 已删
    //   复用 Copy.tagLabel / Copy.delete / Copy.selectedCount / Copy.sidebarUnfiled / Copy.create (不变)
    //   Copy.more 保留 (跟 contextual 无关, 是通用 label)
    // ToastView — undo/close .help (含 ⌘Z glyph)
    //   注: 复用 Copy.undo ("撤销") 给主 Text, .help 单独走新 key 保留快捷键 glyph
    static let toastUndoHelp = String(localized: "toastUndoHelp", defaultValue: "撤销 (⌘Z)")
    static let toastCloseHelp = String(localized: "toastCloseHelp", defaultValue: "关闭")
    // CellContextMenuModifier — 3 tier 分组 (视图 / 编辑 / 分享) + 旋转 submenu
    static let contextMenuRotateLeft = String(localized: "contextMenuRotateLeft", defaultValue: "向左旋转")
    static let contextMenuRotateRight = String(localized: "contextMenuRotateRight", defaultValue: "向右旋转")
    static let contextMenuRotateSubmenu = String(localized: "contextMenuRotateSubmenu", defaultValue: "旋转")
    static let contextMenuViewSubmenu = String(localized: "contextMenuViewSubmenu", defaultValue: "视图")
    static let contextMenuEdit = String(localized: "contextMenuEdit", defaultValue: "编辑")
    static let contextMenuShare = String(localized: "contextMenuShare", defaultValue: "分享")

    // MARK: - V6.37.6: 筛选 popover
    // FilterCategory — 4 个筛选维度类别 label
    //   注: 复用 Copy.tagLabel ("标签"), Copy.filter ("筛选"), Copy.sidebarAll ("全部")
    static let filterCategoryFolder = String(localized: "filterCategoryFolder", defaultValue: "文件夹")
    static let filterCategoryShape = String(localized: "filterCategoryShape", defaultValue: "形状")
    static let filterCategoryRating = String(localized: "filterCategoryRating", defaultValue: "评分")
    // FilterUnifiedPopoverController — header + clear button
    static let filterPopoverClear = String(localized: "filterPopoverClear", defaultValue: "清除")
    // rating segment "≥N 星" (含 %lld)
    static func filterPopoverMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "filterPopoverMinRating", defaultValue: "≥%lld 星"), rating)
    }

    // MARK: - V6.37.7: 网格/列表/时间线 + 日期分组
    // ViewMode enum — timeline 复用 Copy.viewModeTimeline (V6.12.17 在 '设置面板' MARK 已定义)
    //   grid/list 复用 Copy.layoutModeSquareFit / layoutModeList (V6.37.1 已定义)
    // PhotoThumbnailView — drag 计数 + a11y hint
    static func thumbnailDragCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "thumbnailDragCount", defaultValue: "共 %lld 张"), count)
    }
    static let thumbnailAccessibilityHint = String(localized: "thumbnailAccessibilityHint", defaultValue: "单击切换选中, 双击进入沉浸式查看, 右键显示更多操作")
    // PhotoGridView — 6 个 grid title (3 复用 + 3 新)
    //   复用: Copy.sidebarUnfiled ("待整理"), Copy.sidebarDuplicates ("重复图"), Copy.sidebarAll ("全部")
    //   ViewMode.monthLabel 复用 Copy.dateSectionMonthLabel(_:) (V6.37.1 已加)
    static func gridTitleSearch(_ query: String) -> String {
        String.localizedStringWithFormat(String(localized: "gridTitleSearch", defaultValue: "搜索: %@"), query)
    }
    static let gridTitleRecent7Days = String(localized: "gridTitleRecent7Days", defaultValue: "最近 7 天")
    static let gridTitleLargeFiles = String(localized: "gridTitleLargeFiles", defaultValue: "大图(>5MB)")

    // MARK: - V6.37.8: 空态 + 圈选提示 + 批量重命名 + TrashDetail hint
    // V6.37.8 printf 修复: hintTrashAutoPurge 原 Swift 字符串插值 '...\(days) 天...' — i18n 盲点
    //   之前 Copy.swift:325-327 整个函数体是字面拼接, zh-Hant 不能改 word order
    //   现在 String.localizedStringWithFormat(%lld) 走 printf, zh-Hant 翻译可调整语序
    static func hintTrashAutoPurge(days: Int) -> String {
        String.localizedStringWithFormat(String(localized: "hintTrashAutoPurge", defaultValue: "删除的图片会出现在这里，%lld 天后自动永久清除"), days)
    }
    // V6.74.6: 删 marqueeHintSubtitle / marqueeHintDismiss — MarqueeHintView 浮层撤掉
    // BatchRenameSheet — 模板 / 预览 section title + 重名 warning (%lld)
    static let batchRenameTemplateTitle = String(localized: "batchRenameTemplateTitle", defaultValue: "模板")
    static let batchRenamePreviewTitle = String(localized: "batchRenamePreviewTitle", defaultValue: "预览")
    static func batchRenameCollisionWarning(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "batchRenameCollisionWarning", defaultValue: "模板会产生 %lld 个重名 — Apply 时会自动加 _1 _2 后缀"), count)
    }

    // MARK: - V6.37.9: Models + ViewModels + Copy 自身修复收尾
    // GridViewModel — sidebar enum case + status text + 各种 toast
    static let gridViewTitleAll = String(localized: "gridViewTitleAll", defaultValue: "全部照片")
    // status: "X 张 · Y" (%lld + %@) + " · 已筛选 (X)" suffix
    static func statusCountAndSize(_ count: Int, size: String) -> String {
        String.localizedStringWithFormat(String(localized: "statusCountAndSize", defaultValue: "%lld 张 · %@"), count, size)
    }
    static func statusFilteredSuffix(_ activeCount: Int) -> String {
        String.localizedStringWithFormat(String(localized: "statusFilteredSuffix", defaultValue: " · 已筛选 (%lld)"), activeCount)
    }
    // delete alert: "X 张图片" (%lld)
    static func alertDeleteNPhotos(_ n: Int) -> String {
        String.localizedStringWithFormat(String(localized: "alertDeleteNPhotos", defaultValue: "%lld 张图片"), n)
    }
    // duplicates alert: "发现 X 张已存在 / Y 张新文件" (%lld + %lld)
    static func duplicatesFoundBreakdown(_ existing: Int, newCount: Int) -> String {
        String.localizedStringWithFormat(String(localized: "duplicatesFoundBreakdown", defaultValue: "发现 %lld 张已存在 / %lld 张新文件"), existing, newCount)
    }
    // 选空 toast (3 类)
    static let toastSelectShareFirst = String(localized: "toastSelectShareFirst", defaultValue: "请先选择要分享的图片")
    static let toastSelectRotateFirst = String(localized: "toastSelectRotateFirst", defaultValue: "请先选择要旋转的图片")
    static let toastSelectSpeakFirst = String(localized: "toastSelectSpeakFirst", defaultValue: "请先选择要朗读的图片")
    // rotate toast + undo
    static func toastRotated(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotated", defaultValue: "已旋转 %lld 张图片"), count)
    }
    static func toastUndoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastUndoRotate", defaultValue: "已撤销旋转 %lld 张"), count)
    }
    static func undoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoRotate", defaultValue: "旋转 %lld 张照片"), count)
    }

    // V6.94.1: Markup (PencilKit 标注) i18n keys — P0 #3
    //   跟 undoRotate 同 pattern — %lld 张照片 (虽然 markup 实际只 1 张, 但统一 pattern)
    static func undoMarkup(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoMarkup", defaultValue: "标注 %lld 张照片"), count)
    }
    /// V6.138: 标注保存失败 toast (context.save 抛错, 数据没写进 SwiftData)
    ///   callback 由 MarkupService.applyMarkup 触发, MarkupSheet 接 ContentViewModel 后转 toast
    static var markupSaveFailed: String {
        String(localized: "markupSaveFailed", defaultValue: "标注保存失败")
    }
    /// V6.139: 旧默认导入位置 (V6.39.1 存 file:// 绝对路径) → security-scoped bookmark 迁移失败
    ///   启动时检测, Settings.init() 写 legacyMigrationFailed=true, ContentViewModel.checkLegacyMigrationFailed 弹 toast
    ///   "默认导入位置无法迁移, 请在偏好设置中重新选择"
    static var legacyImportLocationMigrationFailed: String {
        String(localized: "legacyImportLocationMigrationFailed", defaultValue: "旧版默认导入位置无法迁移, 请在偏好设置中重新选择")
    }
    static var markupMenu: String {
        String(localized: "markupMenu", defaultValue: "标注...")
    }
    static var markupSheetDone: String {
        String(localized: "markupSheetDone", defaultValue: "完成")
    }
    static var markupSheetCancel: String {
        String(localized: "markupSheetCancel", defaultValue: "取消")
    }
    // V6.94.1: MarkupTool.localized label — 4 个工具 (pen/marker/eraser/lasso)
    static func markupTool(_ rawValue: String) -> String {
        switch rawValue {
        case "pen":    return String(localized: "markupToolPen", defaultValue: "钢笔")
        case "marker": return String(localized: "markupToolMarker", defaultValue: "记号笔")
        case "eraser": return String(localized: "markupToolEraser", defaultValue: "橡皮擦")
        case "lasso":  return String(localized: "markupToolLasso", defaultValue: "套索")
        default:       return rawValue
        }
    }

    // speak 反馈 (含 filename %@)
    static func speakOnePhoto(_ filename: String) -> String {
        String.localizedStringWithFormat(String(localized: "speakOnePhoto", defaultValue: "已选 1 张照片，文件名 %@"), filename)
    }
    static func speakMultiplePhotos(_ count: Int, firstFilename: String) -> String {
        String.localizedStringWithFormat(String(localized: "speakMultiplePhotos", defaultValue: "已选 %lld 张照片，第一张 %@"), count, firstFilename)
    }
    // undo descriptions (delete 1/多)
    static let undoDeleteOne = String(localized: "undoDeleteOne", defaultValue: "删除 1 张照片")
    static func undoDeleteMany(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoDeleteMany", defaultValue: "删除 %lld 张照片"), count)
    }
    // restore / moved toast
    static func toastRestored(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRestored", defaultValue: "已恢复 %lld 张图片"), count)
    }
    static func toastMovedToRecycleBinCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastMovedToRecycleBinCount", defaultValue: "已移到回收站 %lld 张"), count)
    }
    // folder unfiled fallback
    static let folderNameUnfiledFallback = String(localized: "folderNameUnfiledFallback", defaultValue: "未整理")
    // undo description for batch move (%lld + %@)
    static func undoMoveToFolder(_ count: Int, folderName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoMoveToFolder", defaultValue: "移动 %lld 张照片到 %@"), count, folderName)
    }
    // batch rename undo + 3 toast
    static func undoBatchRename(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoBatchRename", defaultValue: "批量重命名 %lld 张照片"), count)
    }
    static func toastBatchRenamePartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenamePartialFail", defaultValue: "部分重命名失败:%lld 张"), count)
    }
    static func toastBatchRenameSuccess(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameSuccess", defaultValue: "已重命名 %lld 张照片"), count)
    }
    // V6.58 (audit P1.4): BatchRenameTemplate 极端撞名 _1.._9999 耗尽 报告
    static func toastBatchRenameCollisions(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameCollisions", defaultValue: "%lld 张照片重命名跳过（已有 _1.._9999 同名文件）"), count)
    }
    // V6.62 (P3.1 + P3.2): drag-drop fetch 失败 toast — 之前 try? 静默 fail-open
    static func toastBatchMoveFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchMoveFetchFailed", defaultValue: "移动照片失败：%@"), reason)
    }
    // V6.95.0: trash drag-drop fetch 失败 — 区别于 move (P3.1 一直错用 move 文案)
    static func toastTrashFetchFailed(_ reason: String) -> String {
        String.localizedStringWithFormat(String(localized: "toastTrashFetchFailed", defaultValue: "删除照片失败：%@"), reason)
    }
    static func toastBatchRenameUndoPartialFail(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastBatchRenameUndoPartialFail", defaultValue: "部分撤销失败:%lld 张"), count)
    }
    // batch rating undo description
    static func undoRate(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoRate", defaultValue: "评分 %lld 星"), rating)
    }
    // Export / Import panel title
    static let exportPanelTitle = String(localized: "exportPanelTitle", defaultValue: "选择导出位置")
    static let importPanelTitle = String(localized: "importPanelTitle", defaultValue: "选择图片或文件夹")

}
