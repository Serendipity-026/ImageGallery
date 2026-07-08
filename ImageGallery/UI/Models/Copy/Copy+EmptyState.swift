//
//  Copy+EmptyState.swift
//  ImageGallery
//
//  V6.136.1: 抽 Copy 段 V6.08 EmptyState 文案 → Copy+EmptyState.swift
//    跟 V6.41 Copy+Core / V6.41.1 Copy+UI / V6.41.2 Copy+Settings 范式一致
//    抽 14 个 MARK group 段中 V6.08 EmptyState 段 (L44-L117, 74 行, 41 个 let/func)
//    PhotoGridEmptyState / EmptyStateView / 各种 empty 业务独立, 调用方集中
//    0 业务逻辑改动, 0 调用方变化 (Copy.importAction / Copy.hintFilterAdjust 等直接访问 OK)
//
//  关联字段:
//    - PhotoGridEmptyState (Views/Detail/) — 调用 Copy.importAction / Copy.hintStartImport 等
//    - EmptyStateView (Views/Detail/EmptyStateView.swift) — 调用 Copy.emptyXxx 系列
//    - AllEmptyStates 业务 (filter / folder / tag / duplicates 等 9 种空态)
//    - 工具栏 / CTA / hint 文案 (Copy.toolbarImport 由主 file 收口, 不在本段)
//
//  段范围: L44-L117 (V6.08 PhotoGridEmptyState 文案 段)
//  其他段保留主 file: V6.08 启动失败 / V6.12.x Settings / V6.37.x 全段
//

import Foundation

extension Copy {
    // MARK: - V6.08: PhotoGridEmptyState 文案 (整个文件 hardcoded → Copy 字典)
    /// CTA 主/次按钮
    static let clearSearch = String(localized: "clearSearch", defaultValue: "清除搜索")
    /// 跟 toolbarImport("导入") 区别——空状态 CTA 是完整短语
    static let importAction = String(localized: "importAction", defaultValue: "导入图片")
    // V6.21.4 (audit fix #7): 删 hardcoded "(⌘O)" — 应该由 caller 拼接 (避免 i18n 风险)
    //   主 CTA label 现在用 "\(Copy.importAction) (⌘O)" 在 PhotoGridEmptyState 拼接
    // V6.21.4 (audit fix #6): 删 dragPhotosHere — 副 CTA "拖入图片" 死按钮改回 visual hint
    //   hintStartImport 已经有 "拖入图片，或点击'导入图片'开始添加" 文案
    static let viewAll = String(localized: "viewAll", defaultValue: "查看全部")
    // V6.11: ActiveFiltersBar fallback 文案入库 (folderName 查不到 / tagName 查不到时)
    static let unknownFolder = String(localized: "unknownFolder", defaultValue: "未知文件夹")
    static let unknownTag = String(localized: "unknownTag", defaultValue: "未知标签")
    // V6.12: ActiveFiltersBar '≥ N 星' 旁路 (Q14)
    static func minRatingStars(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "minRatingStars", defaultValue: "≥ %lld 星"), n) }
    // V6.446 (P2 polish): toolbar 评分 chip "全部" — 跟 minRatingStars 配对 (minRatingStars(0) 也是 ≥ 0 星 不太自然)
    static let ratingAny = String(localized: "ratingAny", defaultValue: "全部")
    // V6.12: StatusBar 'X 项筛选' 旁路 (Q7)
    static func activeFilterBadge(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "activeFilterBadge", defaultValue: "%lld 项筛选"), n) }
    // V6.12: StatusBar thumbnailSizeLabel 4 档旁路 (Q7)
    static let thumbnailSizeCompact = String(localized: "thumbnailSizeCompact", defaultValue: "特小 70pt")
    static let thumbnailSizeSmall = String(localized: "thumbnailSizeSmall", defaultValue: "小 110pt")
    static let thumbnailSizeMedium = String(localized: "thumbnailSizeMedium", defaultValue: "中 200pt")
    static let thumbnailSizeLarge = String(localized: "thumbnailSizeLarge", defaultValue: "大 250pt")
    // V6.12: DetailPane 存储错误 (Q9)
    static let storageUnavailableTitle = String(localized: "storageUnavailableTitle", defaultValue: "存储不可用")
    static let storageRetry = String(localized: "storageRetry", defaultValue: "重试")
    // V6.162 (C21 follow-up): fatal error alert 文案 — ContentView 顶层 .alert 标题
    //   Photos 真版 destructive alert 标题范式: "无法继续" / "操作失败" / "严重错误" 等
    //   简短明确, 提示用户这是不可恢复的严重错误
    static let fatalErrorTitle = String(localized: "fatalErrorTitle", defaultValue: "严重错误")
    // V6.162: "好" button 文案 — fatal alert 唯一 dismiss 入口 (跟 .dismiss / nil recovery 配对)
    static let ok = String(localized: "ok", defaultValue: "好")
    // V6.162: contactSupport recovery 提示 — alert message 追加行
    //   含 support 邮箱 + 附 crash log 引导 (跟 V6.64.2 Help 菜单 "Reveal Crash Logs" 范式一致)
    static let fatalContactSupportHint = String(localized: "fatalContactSupportHint", defaultValue: "请在「帮助 → 显示崩溃日志」中附 log 反馈给开发者。")
    // V6.95.1 part 6 follow-up-5: Immersive 视图 polish 文案
    /// 大图加载失败时的重试按钮
    static let immersiveRetry = String(localized: "immersiveRetry", defaultValue: "重试")
    /// V6.95.35 (批 2 P1-6): 大图加载失败时 "在 Finder 中显示" 按钮
    static let immersiveRevealInFinder = String(localized: "immersiveRevealInFinder", defaultValue: "在 Finder 中显示")
    /// V6.95.36 (批 3 P3-2): 大图加载失败时 (格式不支持) 标题
    ///   Photos 真版: 不支持格式时显示明确文案, 而非通用 "加载失败"
    ///   列出支持的格式让用户知道应该用什么格式
    static let immersiveUnsupportedFormatTitle = String(localized: "immersiveUnsupportedFormatTitle", defaultValue: "不支持此格式")
    /// V6.95.36 (批 3 P3-2): 列出支持的图片格式
    static let immersiveSupportedFormats = String(localized: "immersiveSupportedFormats", defaultValue: "支持格式: JPG, PNG, HEIC, TIFF, BMP, GIF, WebP")
    /// 大图加载失败时的副标题 (文件名)
    static let immersiveLoadFailedSubtitle = String(localized: "immersiveLoadFailedSubtitle", defaultValue: "加载失败")
    /// 上一张按钮 tooltip
    static let immersivePrevHelp = String(localized: "immersivePrevHelp", defaultValue: "上一张 (←)")
    /// 下一张按钮 tooltip
    static let immersiveNextHelp = String(localized: "immersiveNextHelp", defaultValue: "下一张 (→)")
    /// 关闭按钮 tooltip
    static let immersiveCloseHelp = String(localized: "immersiveCloseHelp", defaultValue: "关闭 (Esc)")
    // V6.12: TrashDetailView help tooltip (Q10)
    static let emptyRecycleBinHelp = String(localized: "emptyRecycleBinHelp", defaultValue: "永久删除回收站里所有照片（无法恢复）")
    /// 空状态标题——按 empty 场景分类
    // V6.443 (P0 empty state polish, 2026-07-05): 文案按 sidebar / filter 差异化
    //   之前 V6.08 / V6.95.26 文案通用, 用户反馈"没有重复的图片"类陈述偏冷淡
    //   改: 语气改为欢迎 + 引导 (类似 Photos 真版 "No photos yet" + "Drag photos here" 2 句式)
    //   续 V6.443.1 新增函数 emptyFolderInName / emptyTagInName 含具体名
    static let emptyNoMatchFilter = String(localized: "emptyNoMatchFilter", defaultValue: "当前筛选下没有匹配的照片")
    static let emptyNoMatchSearch = String(localized: "emptyNoMatchSearch", defaultValue: "未找到与此搜索匹配的照片")
    static let emptyUnfiled = String(localized: "emptyUnfiled", defaultValue: "还没有未归档的照片")
    static let emptyFolder = String(localized: "emptyFolder", defaultValue: "这个文件夹还没有照片")
    static let emptyTag = String(localized: "emptyTag", defaultValue: "还没有带此标签的照片")
    static let emptyDuplicates = String(localized: "emptyDuplicates", defaultValue: "还没有发现重复照片")
    static let emptyRecent7Days = String(localized: "emptyRecent7Days", defaultValue: "最近 7 天还没有新照片")
    static let emptyLargeFiles = String(localized: "emptyLargeFiles", defaultValue: "还没有大于 5 MB 的大图")
    static let emptyNoPhotosYet = String(localized: "emptyNoPhotosYet", defaultValue: "还没有照片")
    // V6.443.1 (P0 empty state polish, 2026-07-05): 含具体名的插值版文案
    //   Photos 真版空状态范式: 「这个 [位置] 还没有照片」(位置具体化)
    //   跟 V6.95.4 hintTrashAutoPurge(days:) printf %lld 同模式 (翻译兼容插值)
    //   调用方: PhotoGridEmptyState.text — folder != nil / tag != nil 分支调函数版
    static func emptyFolderInName(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "emptyFolderInName", defaultValue: "「%@」还没有照片"), name)
    }
    static func emptyTagInName(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "emptyTagInName", defaultValue: "还没有带「#%@」标签的照片"), tagName)
    }
    /// 空状态副提示
    // V6.443 (P0 empty state polish, 2026-07-05): 副提示更具引导性
    //   之前 V6.08 hint 文案信息密度偏低 (e.g. "试试其他关键词" 不告诉用户去哪试)
    //   改: 副提示明确告诉用户在哪操作 — Photos 真版空状态范式
    static let hintFilterAdjust = String(localized: "hintFilterAdjust", defaultValue: "调整侧边栏筛选，或回到「全部」查看所有照片")
    static let hintSearchOther = String(localized: "hintSearchOther", defaultValue: "试试搜索其他关键词，或清除搜索查看全部")
    static let hintMoveToFolder = String(localized: "hintMoveToFolder", defaultValue: "拖动照片到左侧的文件夹中即可整理")
    static let hintAutoImportToFolder = String(localized: "hintAutoImportToFolder", defaultValue: "把照片拖到这里，或导入时指定此文件夹")
    static let hintAddTagInDetail = String(localized: "hintAddTagInDetail", defaultValue: "打开任意照片，在右侧详情中添加此标签")
    static let hintDuplicatesAuto = String(localized: "hintDuplicatesAuto", defaultValue: "导入相同的照片后，会自动归入这里")
    // V6.443.2 (P0 empty state polish, 2026-07-05): 之前漏的 2 个场景 hint
    //   recent7Days / largeFiles 走 import CTA 但之前 hint 一致 (Copy.hintStartImport)
    //   改: 给 2 场景各自专属 hint
    static let hintRecent7Days = String(localized: "hintRecent7Days", defaultValue: "导入新照片后会按时间顺序自动出现在这里")
    static let hintLargeFiles = String(localized: "hintLargeFiles", defaultValue: "超过 5 MB 的照片会自动归入这里")
    /// V6.37.8: hintTrashAutoPurge 已迁移到 V6.37.8 MARK — printf %lld 而非 Swift 字符串插值
    static let hintStartImport = String(localized: "hintStartImport", defaultValue: "拖入图片，或点击“导入图片”开始添加")
}
