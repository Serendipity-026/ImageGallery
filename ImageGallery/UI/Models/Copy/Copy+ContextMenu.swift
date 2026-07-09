//
//  Copy+ContextMenu.swift
//  ImageGallery
//
//  V6.144.4: 抽 Copy 上下文菜单 + 详情面板 + 详情错误 toast + 批量重命名 + 智能文件夹 段 → Copy+ContextMenu.swift + 主 file 收口
//    V5.50-8 扩展: 上下文菜单 / 详情面板 (contextMenuXxx / detailXxx 21 let+func)
//    V6.08: 详情面板错误 toast (toastBatchMoveFetchFailed / toastTrashFetchFailed / 4 let+func)
//    P4.2: 批量重命名 (batchRenameXxx 13 let+func, 跟 GridViewModel+BatchRename 配对)
//    P4.1.1: 智能文件夹 (smartFolderXxx 8 let+func, 跟 GridViewModel+BatchRename 配对)
//    之前在 Copy+UI.swift (跟 a11y + V5.50-4-7 + V6.08 + P4.1.1/P4.2 同 file, V6.144.1-3 抽走 3 段)
//    抽出理由: 上下文菜单 + 详情 + toast + 批量重命名 + 智能文件夹 都是"操作/动作层 UI 文案" — 跟 a11y (V6.144.1) + 视图模式/菜单/Confirm/输入框 (V6.144.2) + 排序/工具栏 (V6.144.3) 主题归类
//    范式: enum Copy extension (跟 V6.144.1-3 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.contextMenuXxx / Copy.detailXxx / Copy.toastXxx / Copy.batchRenameXxx / Copy.smartFolderXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - PhotoContextMenuModifier / DetailView (Views/Detail) — contextMenuXxx / detailXxx 配对
//    - ToastManager (Models/ViewModel) — toastXxx 配对
//    - GridViewModel+BatchRename (Models/ViewModel) — batchRenameXxx + smartFolderXxx 配对
//    - SmartFolderView (Views) — smartFolderXxx 配对
//

import Foundation

extension Copy {
    // MARK: - 上下文菜单 / 详情面板 (V5.50-8 扩展)
    /// 移动 / 文件夹 / 标签
    static let removeFromFolder = String(localized: "removeFromFolder", defaultValue: "移出文件夹")
    static let moveToFolder = String(localized: "moveToFolder", defaultValue: "移动到文件夹")
    static let manageTags = String(localized: "manageTags", defaultValue: "管理标签")
    static let addTagAction = String(localized: "addTagAction", defaultValue: "加标签")
    static let deleteTag = String(localized: "deleteTag", defaultValue: "删除标签")
    static let deleteFolder = String(localized: "deleteFolder", defaultValue: "删除文件夹")
    /// 通用 action label
    static let contextMenuOpen = String(localized: "contextMenuOpen", defaultValue: "打开")
    static let contextMenuFavorite = String(localized: "contextMenuFavorite", defaultValue: "收藏")
    static let contextMenuUnfavorite = String(localized: "contextMenuUnfavorite", defaultValue: "取消收藏")
    static let addToAlbum = String(localized: "addToAlbum", defaultValue: "加入相簿")
    static let contextMenuShowInfo = String(localized: "contextMenuShowInfo", defaultValue: "显示信息")
    static let copyAction = String(localized: "copyAction", defaultValue: "复制")
    // V6.446 (P2 polish): 复制文件名 (纯文本) — 跟 copyAction (复制 fileURL promise) 互补
    static let copyFilename = String(localized: "copyFilename", defaultValue: "复制文件名")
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
