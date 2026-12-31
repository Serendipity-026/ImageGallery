//
//  Copy+ContextMenu.swift
//  ImageGallery
//
//  Context menu, detail panel, batch rename, and smart folder copy.
//

import Foundation

extension Copy.Navigation {
    // MARK: - 上下文菜单 / 详情面板
    /// 移动 / 文件夹 / 标签
    static let removeFromFolder = String(localized: "removeFromFolder", defaultValue: "移出文件夹")
    static let moveToFolder = String(localized: "moveToFolder", defaultValue: "移动到文件夹")
    static let manageTags = String(localized: "manageTags", defaultValue: "管理标签")
    static let addTagAction = String(localized: "addTagAction", defaultValue: "加标签")
    static let deleteTag = String(localized: "deleteTag", defaultValue: "删除标签")
    static let deleteFolder = String(localized: "deleteFolder", defaultValue: "删除文件夹")
    /// 通用 action label
    static let contextMenuOpen = String(localized: "contextMenuOpen", defaultValue: "打开")
    static let openInDefaultApp = String(localized: "openInDefaultApp", defaultValue: "在默认应用中打开")
    static let addToAlbum = String(localized: "addToAlbum", defaultValue: "加入项目")
    static let contextMenuShowInfo = String(localized: "contextMenuShowInfo", defaultValue: "显示详情")
    static let codeCopied = String(localized: "codeCopied", defaultValue: "已复制")
    static let copyCode = String(localized: "copyCode", defaultValue: "复制代码")
    static let copyAction = String(localized: "copyAction", defaultValue: "复制")
    static let copyFilename = String(localized: "copyFilename", defaultValue: "复制文件名")
    static let revealInFinder = String(localized: "revealInFinder", defaultValue: "在 Finder 中显示")
    static let relinkOriginalPhoto = String(localized: "relinkOriginalPhoto", defaultValue: "重新定位原文件…")
    /// 评分——分组标题
    static let ratingCategory = String(localized: "ratingCategory", defaultValue: "评分")
    /// 评分——"N 星" 标签
    static func ratingStars(_ n: Int, bundle: Bundle = .main) -> String {
        if n == 1 {
            return String(localized: "ratingStarsOne", defaultValue: "1 星", bundle: bundle)
        }
        return String.localizedStringWithFormat(String(localized: "ratingStars", defaultValue: "%lld 星", bundle: bundle), n)
    }
    /// 多选 / 回收站 / 重复图
    static let cancelMultiSelect = String(localized: "cancelMultiSelect", defaultValue: "取消多选 (Esc)")
    static let restoreSelected = String(localized: "restoreSelected", defaultValue: "恢复选中")
    static let permanentlyDeleteSelected = String(localized: "permanentlyDeleteSelected", defaultValue: "永久删除选中")
    /// "清空回收站"——区别于 Copy.empty = "清空" (按钮短名)
    static let emptyRecycleBinAction = String(localized: "emptyRecycleBinAction", defaultValue: "全部删除")
    static let keepNewestPerGroup = String(localized: "keepNewestPerGroup", defaultValue: "保留每组最新")
    // MARK: - 详情面板错误 toast
    /// 文件重命名失败 (DetailView.renamePhoto 磁盘 moveItem 失败)
    static func renameFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "renameFailed", defaultValue: "重命名失败：%@"), filename) }
    /// 重命名遇到同名文件
    static func renameTargetExists(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "renameTargetExists", defaultValue: "重命名失败：%@ 已存在"), filename) }

    // MARK: - 批量重命名
    /// File 菜单项 + mini toolbar 按钮共用
    static let batchRenameTitle = String(localized: "batchRenameTitle", defaultValue: "批量重命名")
    /// Sheet 模板输入框 placeholder
    static let batchRenameTemplatePlaceholder = String(localized: "batchRenameTemplatePlaceholder", defaultValue: "file_{n:3}")
    /// Sheet 标题 — "重命名 N 张照片" (printf 插值, 见 [[swift-stringlocalized-pitfalls]])
    static func batchRenameSheetTitle(_ count: Int) -> String {
        if count == 1 { return String(localized: "renameOneFile", defaultValue: "重命名 1 个文件") }
        return String.localizedStringWithFormat(String(localized: "batchRenameSheetTitle", defaultValue: "重命名 %lld 个文件"), count)
    }
    /// Sheet preview 尾巴 — "等 N 个" (前 3 张之外的提示)
    static func batchRenamePreviewSuffix(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "batchRenamePreviewSuffix", defaultValue: "共 %lld 个文件"), count) }
    /// Sheet 模板语法提示
    static let batchRenameTokenHint = String(localized: "batchRenameTokenHint", defaultValue: "可用占位符：{n} 序列号 · {n:N} 零填充 · {originalName} 原文件名")
    static let batchRenameTemplateInvalid = String(localized: "batchRenameTemplateInvalid", defaultValue: "模板不能包含 /、:、\\ 或控制字符")
    /// Apply 按钮
    static let apply = String(localized: "apply", defaultValue: "应用")

    // MARK: - 智能文件夹
    /// Sheet 标题
    static let smartFolderSheetTitle = String(localized: "smartFolderSheetTitle", defaultValue: "新建智能项目")
    /// Name 字段 placeholder
    static let smartFolderNamePlaceholder = String(localized: "smartFolderNamePlaceholder", defaultValue: "智能项目名称")
    /// Section: 图标
    static let smartFolderIconSection = String(localized: "smartFolderIconSection", defaultValue: "图标")
    /// Section: 筛选条件
    static let smartFolderFilterSection = String(localized: "smartFolderFilterSection", defaultValue: "筛选条件")
    static let smartFolderEmptyFilterHint = String(localized: "smartFolderEmptyFilterHint", defaultValue: "当前没有筛选条件，智能项目将匹配图库中的全部素材。")
    /// Sidebar row context menu — mirrors the album/tag management actions.
    static let renameSmartFolder = String(localized: "renameSmartFolder", defaultValue: "重命名智能项目")
    static let deleteSmartFolder = String(localized: "deleteSmartFolder", defaultValue: "删除智能项目")
    /// currentViewTitle fallback (smart folder 已删, 但 sidebarSelection 还在)
    static let smartFolderFallback = String(localized: "smartFolderFallback", defaultValue: "智能项目")
}
