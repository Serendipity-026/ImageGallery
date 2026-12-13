//
//  Copy+EmptyState.swift
//  ImageGallery
//
//  Empty state, error recovery, and immersive loading copy.
//

import Foundation

extension Copy {
    // MARK: - PhotoGridEmptyState 文案
    /// CTA 主/次按钮
    static let clearSearch = String(localized: "clearSearch", defaultValue: "清除搜索")
    /// 跟 toolbarImport("导入") 区别——空状态 CTA 是完整短语
    static let importAction = String(localized: "importAction", defaultValue: "导入图片")
    static let viewAll = String(localized: "viewAll", defaultValue: "查看全部")
    static let unknownFolder = String(localized: "unknownFolder", defaultValue: "未知文件夹")
    static let unknownTag = String(localized: "unknownTag", defaultValue: "未知标签")
    static func minRatingStars(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "minRatingStars", defaultValue: "≥ %lld 星"), n) }
    static let ratingAny = String(localized: "ratingAny", defaultValue: "全部")
    static func activeFilterBadge(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "activeFilterBadge", defaultValue: "%lld 项筛选"), n) }
    static let storageUnavailableTitle = String(localized: "storageUnavailableTitle", defaultValue: "存储不可用")
    static let storageRetry = String(localized: "storageRetry", defaultValue: "重试")
    static let fatalErrorTitle = String(localized: "fatalErrorTitle", defaultValue: "严重错误")
    static let ok = String(localized: "ok", defaultValue: "好")
    static let fatalContactSupportHint = String(localized: "fatalContactSupportHint", defaultValue: "请在「帮助 → 显示崩溃日志」中附 log 反馈给开发者。")

    // MARK: - Immersive loading
    /// 大图加载失败时的重试按钮
    static let immersiveRetry = String(localized: "immersiveRetry", defaultValue: "重试")
    static let viewerPreviewLoading = String(localized: "viewerPreviewLoading", defaultValue: "正在准备高质量预览…")
    static let viewerPreviewRetryHelp = String(localized: "viewerPreviewRetryHelp", defaultValue: "重新载入高质量预览 (R)")
    /// 大图加载失败时 "在 Finder 中显示" 按钮
    static let immersiveRevealInFinder = String(localized: "immersiveRevealInFinder", defaultValue: "在 Finder 中显示")
    /// 大图加载失败时 (格式不支持) 标题
    static let immersiveUnsupportedFormatTitle = String(localized: "immersiveUnsupportedFormatTitle", defaultValue: "不支持此格式")
    /// 列出支持的图片格式
    static let immersiveSupportedFormats = String(localized: "immersiveSupportedFormats", defaultValue: "支持格式: JPG, PNG, HEIC, TIFF, BMP, GIF, WebP")
    /// 大图加载失败时的副标题 (文件名)
    static let immersiveLoadFailedSubtitle = String(localized: "immersiveLoadFailedSubtitle", defaultValue: "加载失败")
    /// 上一张按钮 tooltip
    static let immersivePrevHelp = String(localized: "immersivePrevHelp", defaultValue: "上一张 (←)")
    /// 下一张按钮 tooltip
    static let immersiveNextHelp = String(localized: "immersiveNextHelp", defaultValue: "下一张 (→)")
    /// 关闭按钮 tooltip
    static let immersiveCloseHelp = String(localized: "immersiveCloseHelp", defaultValue: "关闭 (Esc)")
    // Empty trash help tooltip.
    static let emptyRecycleBinHelp = String(localized: "emptyRecycleBinHelp", defaultValue: "永久删除最近删除中的所有照片（无法恢复）")
    /// 空状态标题——按 empty 场景分类
    static let emptyNoMatchFilter = String(localized: "emptyNoMatchFilter", defaultValue: "当前筛选下没有匹配的照片")
    static let emptyNoMatchSearch = String(localized: "emptyNoMatchSearch", defaultValue: "未找到与此搜索匹配的照片")
    static let emptyUnfiled = String(localized: "emptyUnfiled", defaultValue: "还没有未归档的照片")
    static let emptyFolder = String(localized: "emptyFolder", defaultValue: "这个项目还没有素材")
    static let emptyTag = String(localized: "emptyTag", defaultValue: "还没有带此标签的素材")
    static let emptyDuplicates = String(localized: "emptyDuplicates", defaultValue: "还没有发现重复照片")
    static let emptyRecent7Days = String(localized: "emptyRecent7Days", defaultValue: "最近 7 天还没有新照片")
    static let emptyLargeFiles = String(localized: "emptyLargeFiles", defaultValue: "还没有大于 5 MB 的大图")
    static let emptyNoPhotosYet = String(localized: "emptyNoPhotosYet", defaultValue: "还没有照片")
    static func emptyFolderInName(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "emptyFolderInName", defaultValue: "「%@」还没有素材"), name)
    }
    static func emptyTagInName(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "emptyTagInName", defaultValue: "还没有带「#%@」标签的素材"), tagName)
    }
    /// 媒体类型 / 智能文件夹的范围空状态：不要把「范围为空」说成「筛选无匹配」。
    static func emptyScopedInName(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "emptyScopedInName", defaultValue: "「%@」中暂无项目"), name)
    }
    static let emptySmartFolder = String(localized: "emptySmartFolder", defaultValue: "这个智能文件夹中暂无项目")
    static func hintScopedImport(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "hintScopedImport", defaultValue: "导入%@后会显示在这里"), name)
    }
    static let hintScopedWeb = String(localized: "hintScopedWeb", defaultValue: "从浏览器扩展收藏网页后会显示在这里")
    static let hintSmartFolderAdjust = String(localized: "hintSmartFolderAdjust", defaultValue: "调整这个智能文件夹的条件，或回到「全部」查看所有照片")
    /// 空状态副提示
    static let hintFilterAdjust = String(localized: "hintFilterAdjust", defaultValue: "调整侧边栏筛选，或回到「全部」查看所有照片")
    static let hintSearchOther = String(localized: "hintSearchOther", defaultValue: "试试搜索其他关键词，或清除搜索查看全部")
    static let hintSearchAndFilterAdjust = String(localized: "hintSearchAndFilterAdjust", defaultValue: "试试其他关键词，或调整筛选条件。")
    static let hintMoveToFolder = String(localized: "hintMoveToFolder", defaultValue: "拖动照片到左侧的文件夹中即可整理")
    static let hintAutoImportToFolder = String(localized: "hintAutoImportToFolder", defaultValue: "将素材加入此项目，即可在这里查看")
    static let hintAddTagInDetail = String(localized: "hintAddTagInDetail", defaultValue: "打开任意照片，在右侧详情中添加此标签")
    static let hintDuplicatesAuto = String(localized: "hintDuplicatesAuto", defaultValue: "导入相同的照片后，会自动归入这里")
    static let hintRecent7Days = String(localized: "hintRecent7Days", defaultValue: "导入新照片后会按时间顺序自动出现在这里")
    static let hintLargeFiles = String(localized: "hintLargeFiles", defaultValue: "超过 5 MB 的照片会自动归入这里")
    static let hintStartImport = String(localized: "hintStartImport", defaultValue: "拖入图片，或点击“导入图片”开始添加")
}
