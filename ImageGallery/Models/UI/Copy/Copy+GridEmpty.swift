//
//  Copy+GridEmpty.swift
//  ImageGallery
//
//  V6.148.3: 抽 Copy V6.37.7+8 Grid (网格/列表/时间线) + Empty (空态+圈选+批量重命名+TrashDetail) 段 → Copy+GridEmpty.swift + 主 file 收口
//    V6.37.7: 网格/列表/时间线 + 日期分组 (17 行, 跟 PhotoGridView / PhotoListView / PhotoTimelineView / PhotoThumbnailView 配对)
//      - PhotoThumbnailView: thumbnailDragCount / thumbnailAccessibilityHint (1 func + 1 let, drag 计数 + a11y hint)
//      - PhotoGridView: gridTitleSearch (1 func 含 %@ 插值) / gridTitleRecent7Days / gridTitleLargeFiles (2 let)
//    V6.37.8: 空态 + 圈选提示 + 批量重命名 + TrashDetail hint (14 行, 多个 view 配对)
//      - TrashDetailView: hintTrashAutoPurge (1 func 含 %lld 插值, V6.37.8 printf 修复)
//      - BatchRenameSheet: batchRenameTemplateTitle / batchRenamePreviewTitle (2 let) / batchRenameCollisionWarning (1 func 含 %lld 插值)
//    复用 Copy.viewModeTimeline / Copy.layoutModeSquareFit / Copy.layoutModeList (在 V6.146.3 Copy+Panel.swift) / Copy.dateSectionMonthLabel (V6.37.1 已加)
//    复用 Copy.sidebarUnfiled / Copy.sidebarDuplicates / Copy.sidebarAll (在 V6.145.3 Copy+Sidebar.swift)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 4 MARK 段 同 file, V6.148.1-2 抽走 V6.37.5-6, 剩 V6.37.7-8)
//    抽出理由: Grid+Empty 都是"视图展示层" — 跟 ActionBar (V6.148.1) + Filter (V6.148.2) 主题归类
//    范式: enum Copy extension (跟 V6.148.1-2 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.thumbnailDragCount / Copy.thumbnailAccessibilityHint / Copy.gridTitleXxx / Copy.hintTrashAutoPurge / Copy.batchRenameXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - PhotoGridView / PhotoListView / PhotoTimelineView (Views/Detail) — gridTitleXxx 配对
//    - PhotoThumbnailView (Views/Detail) — thumbnailDragCount / thumbnailAccessibilityHint 配对
//    - TrashDetailView (Views/Detail) — hintTrashAutoPurge 配对
//    - BatchRenameSheet (Views/Detail) — batchRenameXxx 配对
//

import Foundation

extension Copy {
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
}
