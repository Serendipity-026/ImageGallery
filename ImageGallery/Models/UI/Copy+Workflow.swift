//
//  Copy+Workflow.swift
//  ImageGallery
//
//  Copy enum 工作流层微文案 — V6.147 拆 3 file (V6.37.9 5 子段全部抽走, V6.37.5-8 段留主 file, 后续 V6.148 续拆)
//    V6.146.4 起点: 抽 V6.37.5-9 5 MARK 段 → Copy+Workflow.swift (225 行, 收口主 file 命名误导, 实际是 5 段杂项)
//    V6.147 拆 V6.37.9 5 子段 3 file (本 commit 收口):
//      - Copy+Workflow.swift (本 file, ~85 行): 头 + 关联字段 + import + extension 容器 + V6.37.5-8 段 (选中操作条+Toast/筛选 popover/网格日期分组/空态+圈选+批量重命名+TrashDetail hint)
//      - Copy+GridAlert.swift (V6.147.1, 59 行): V6.37.9 段 1 (GridViewModel 状态 + Alert + 选空 + rotate)
//      - Copy+Feedback.swift (V6.147.2, 69 行): V6.37.9 段 2 (Markup + Speak + Undo delete)
//      - Copy+Batch.swift (V6.147.3, ~75 行): V6.37.9 段 3 (Restore + Batch + Export/Import panel)
//    范式: enum Copy extension 跨 file 抽 (跟 V6.146.4 范式一致)
//    0 业务逻辑改动, 0 调用方变化 (Copy.selectedCount / Copy.toastSelectXxx / Copy.undoMarkup / Copy.toastBatchXxx 等直接访问 OK)
//
//  死代码清理 (V6.147.3): 删 V6.37.9 MARK 头 + 段 A 头注释 + 段 B 头注释 (V6.147.1-2 抽走对应段内容后, 头注释变死代码)
//
//  主题归类: V6.37.5-8 段 (ActiveBar+Toast/筛选/网格/空态+圈选+批量重命名+TrashDetail hint) | Status+Alert+选空+rotate (GridViewModel 配对) | Markup+Speak+Undo (操作反馈) | Restore+Batch+Export (批量操作层)
//
//  后续 V6.148 候选: 拆 V6.37.5-8 段 85 行到 4 file (按 MARK 段 1:1 抽)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - 3 个 +Xxx file 的 static let / func 全部 internal, 跨 file 直接访问 OK
//

import Foundation

extension Copy {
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
}
