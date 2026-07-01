//
//  Copy+Settings.swift
//  ImageGallery
//
//  Copy enum Settings 微文案 (EmptyState + Storage + Settings + SidebarFilters + States 段)
//  V6.41.2 (UI refactor): 从 Copy.swift 抽出 — 1 抽 560 行 (1-indexed 21-580)
//
//  抽走段 (14 个 MARK group):
//   - V6.08: PhotoGridEmptyState 文案 (整个文件 hardcoded → Copy 字典, 75+ let+func)
//   - V6.08: ModelContainer 启动失败 (SwiftData 损坏 / schema 不兼容, 2 let+func)
//   - V6.12.15: SettingsView + KeyboardShortcutsSheet + ImageGalleryApp 硬编码英文入库 (14 let+func)
//   - V6.12.18: SettingsView / DetailView / ActiveFiltersBar / ContentViewModel 硬编码入库 (66 let+func)
//   - V6.37.1: 模型枚举 displayName (SmartFolderRule / ImportLocation / ThemeMode / 60+ let)
//   - V6.37.2: 详情面板 (20 let+func)
//   - V6.37.3: Settings + Onboarding + 快捷键速查 (90 let+func)
//   - V6.37.4: 侧栏 + 智能文件夹 (38 let+func)
//   - V6.37.5: 选中操作条 + Toast + 上下文菜单 (16 let+func)
//   - V6.37.6: 筛选 popover (13 let+func)
//   - V6.37.7: 网格/列表/时间线 + 日期分组 (17 let+func)
//   - V6.37.8: 空态 + 圈选提示 + 批量重命名 + TrashDetail hint (15 let+func)
//   - V6.37.9: Models + ViewModels + Copy 自身修复收尾 (126 let+func)
//
//  范式: enum Copy extension (跟 V6.41 Copy+Core / V6.41.1 Copy+UI 范式一致)
//   - 跟 V6.96.33.2 MainSplitView+Navigation 抽 navTick 范式一致
//   - 0 业务逻辑改动, 0 调用方变化 (Copy.settingXxx / Copy.modelXxx / Copy.smartFolderXxx 等直接访问 OK)
//
//  V6.08: PhotoGridEmptyState 整个文件 hardcoded → Copy 字典 (i18n 收口)
//  V6.12.15 / V6.12.18: Settings / DetailView / ActiveFiltersBar / ContentViewModel 硬编码英文入库
//  V6.37.1 ~ V6.37.9: V6.37 i18n 批量入库 (R-13 a11y P2 主菜)
//   - 模型枚举 displayName (V6.37.1): 跟 SwiftData @Model 配对
//   - 详情面板 (V6.37.2): DetailView 配对
//   - Settings + Onboarding + 快捷键速查 (V6.37.3): SettingsView / OnboardingView 配对
//   - 侧栏 + 智能文件夹 (V6.37.4): SidebarView 配对
//   - 选中操作条 + Toast + 上下文菜单 (V6.37.5): ActiveFiltersBar / ToastManager 配对
//   - 筛选 popover (V6.37.6): FilterPopover 配对
//   - 网格/列表/时间线 + 日期分组 (V6.37.7): PhotoGridView 配对
//   - 空态 + 圈选提示 + 批量重命名 + TrashDetail hint (V6.37.8): 多个 view 配对
//   - Models + ViewModels + Copy 自身修复 (V6.37.9): 收尾修复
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
    static let emptyNoMatchFilter = String(localized: "emptyNoMatchFilter", defaultValue: "没有匹配筛选的图片")
    static let emptyNoMatchSearch = String(localized: "emptyNoMatchSearch", defaultValue: "没有匹配的图片")
    static let emptyUnfiled = String(localized: "emptyUnfiled", defaultValue: "没有待整理的图片")
    static let emptyFolder = String(localized: "emptyFolder", defaultValue: "这个文件夹是空的")
    static let emptyTag = String(localized: "emptyTag", defaultValue: "没有带此标签的图片")
    static let emptyDuplicates = String(localized: "emptyDuplicates", defaultValue: "没有重复的图片")
    static let emptyRecent7Days = String(localized: "emptyRecent7Days", defaultValue: "最近 7 天没有新图")
    static let emptyLargeFiles = String(localized: "emptyLargeFiles", defaultValue: "没有大于 5 MB 的图")
    static let emptyNoPhotosYet = String(localized: "emptyNoPhotosYet", defaultValue: "还没有图片")
    /// 空状态副提示
    static let hintFilterAdjust = String(localized: "hintFilterAdjust", defaultValue: "尝试减少筛选条件或调整侧边栏")
    static let hintSearchOther = String(localized: "hintSearchOther", defaultValue: "试试其他关键词")
    static let hintMoveToFolder = String(localized: "hintMoveToFolder", defaultValue: "把图片移动到文件夹来整理")
    static let hintAutoImportToFolder = String(localized: "hintAutoImportToFolder", defaultValue: "导入图片后会自动放到此文件夹")
    static let hintAddTagInDetail = String(localized: "hintAddTagInDetail", defaultValue: "在详情中添加此标签")
    static let hintDuplicatesAuto = String(localized: "hintDuplicatesAuto", defaultValue: "重复图会自动出现在这里")
    /// V6.37.8: hintTrashAutoPurge 已迁移到 V6.37.8 MARK — printf %lld 而非 Swift 字符串插值
    static let hintStartImport = String(localized: "hintStartImport", defaultValue: "拖入图片，或点击“导入图片”开始添加")

    // MARK: - V6.08: ModelContainer 启动失败 (SwiftData 损坏 / schema 不兼容)
    /// ModelContainer.init 失败时显示的全屏错误页文案
    static let databaseInitFailed = String(localized: "databaseInitFailed", defaultValue: "图库无法启动")
    static let databaseInitFailedHint = String(localized: "databaseInitFailedHint", defaultValue: "SwiftData 存储损坏，或当前版本不兼容旧数据库。")
    static let databaseInitReset = String(localized: "databaseInitReset", defaultValue: "重置数据库（删除本地所有数据）")
    static let databaseInitQuit = String(localized: "databaseInitQuit", defaultValue: "退出")
    static let databaseInitResetConfirm = String(localized: "databaseInitResetConfirm", defaultValue: "重置会永久删除所有照片记录、文件夹、标签和回收站。导入的原图文件不会删除（仍在 Finder 里）。确定要继续吗？")
    static let databaseInitResetSuccess = String(localized: "databaseInitResetSuccess", defaultValue: "数据库已重置")

    // MARK: - V6.12.15: SettingsView + KeyboardShortcutsSheet + ImageGalleryApp 硬编码英文入库
    /// About 页面 app 名（之前 SettingsView.swift:452 hardcoded "ImageGallery"）
    /// i18n 准备：未来可 NSLocalizedString("CFBundleDisplayName") 替
    static let appName = String(localized: "appName", defaultValue: "ImageGallery")
    /// About 页面 credit（之前 SettingsView.swift:488 hardcoded "Built with SwiftUI + SwiftData"）
    static let builtWithStack = String(localized: "builtWithStack", defaultValue: "Built with SwiftUI + SwiftData")
    /// KeyboardShortcutsSheet 标题（之前 KeyboardShortcutsSheet.swift:21 hardcoded "Keyboard Shortcuts"）
    static let keyboardShortcutsTitle = String(localized: "keyboardShortcutsTitle", defaultValue: "Keyboard Shortcuts")
    /// 通用 "Done" 按钮（之前 KeyboardShortcutsSheet.swift:24 hardcoded "Done"）
    /// 其他 sheet 关闭按钮 (rename dialog / delete confirm / add tag) 也复用
    static let done = String(localized: "done", defaultValue: "Done")
    /// Help 菜单 "Keyboard Shortcuts…" 项（之前 ImageGalleryApp.swift:205 hardcoded "Keyboard Shortcuts…"）
    static let keyboardShortcutsMenu = String(localized: "keyboardShortcutsMenu", defaultValue: "Keyboard Shortcuts…")

    // MARK: - V6.12.18: SettingsView / DetailView / ActiveFiltersBar / ContentViewModel 硬编码入库
    // SettingsView — toolbar 按钮
    static let settingsResetAll = String(localized: "settingsResetAll", defaultValue: "恢复全部为默认")
    // V6.41: Reset 按钮左侧 label (跟"重置 Onboarding"label 同 pattern)
    static let settingsResetAllLabel = String(localized: "settingsResetAllLabel", defaultValue: "所有偏好设置")
    static let settingsResetAllTooltip = String(localized: "settingsResetAllTooltip", defaultValue: "恢复全部设置为默认")
    // V6.31.3: reset 二次确认 — 防止误触清空用户偏好
    static let settingsResetConfirmTitle = String(localized: "settingsResetConfirmTitle", defaultValue: "恢复全部为默认？")
    static let settingsResetConfirmMessage = String(localized: "settingsResetConfirmMessage", defaultValue: "这将清空你所有的偏好设置（默认排序、视图模式、缩略图大小、外观模式等）。")
    static let settingsResetConfirmAction = String(localized: "settingsResetConfirmAction", defaultValue: "恢复默认")
    static let settingsHelpLabel = String(localized: "settingsHelpLabel", defaultValue: "帮助")
    static let settingsHelpTooltip = String(localized: "settingsHelpTooltip", defaultValue: "使用帮助")
    // SettingsView — picker/slider label
    static let languageLabel = String(localized: "languageLabel", defaultValue: "语言")
    static let settingsSortLabel = String(localized: "settingsSortLabel", defaultValue: "排序")
    static let settingsLayoutLabel = String(localized: "settingsLayoutLabel", defaultValue: "布局")
    static let settingsSizeLabel = String(localized: "settingsSizeLabel", defaultValue: "大小")
    static let settingsAppearanceLabel = String(localized: "settingsAppearanceLabel", defaultValue: "外观")
    static let settingsAutoDedupeLabel = String(localized: "settingsAutoDedupeLabel", defaultValue: "导入时自动去重")
    static let settingsAutoThumbnailsLabel = String(localized: "settingsAutoThumbnailsLabel", defaultValue: "导入时生成缩略图")
    // V6.42: 自动生成缩略图描述 (Photos 风格 row description)
    static let settingsAutoGenerateThumbnailsDescription = String(localized: "settingsAutoGenerateThumbnailsDescription", defaultValue: "导入时自动生成缩略图缓存, 提升后续浏览速度")
    static let settingsFormatLabel = String(localized: "settingsFormatLabel", defaultValue: "格式")
    static let settingsQualityLabel = String(localized: "settingsQualityLabel", defaultValue: "质量")
    static let settingsRetentionLabel = String(localized: "settingsRetentionLabel", defaultValue: "保留时长")
    // SettingsView — Links section
    static let settingsProjectHomepage = String(localized: "settingsProjectHomepage", defaultValue: "项目主页")
    static let settingsHelpDocs = String(localized: "settingsHelpDocs", defaultValue: "使用帮助")
    static let settingsIssueTracker = String(localized: "settingsIssueTracker", defaultValue: "问题反馈")
    // SettingsView — 版权 + 预览 tooltip
    static let settingsCopyright = String(localized: "settingsCopyright", defaultValue: "© 2026 ImageGallery")
    static let settingsThumbnailSizeHelpTooltip = String(localized: "settingsThumbnailSizeHelpTooltip", defaultValue: "实时预览缩略图大小")
    /// SettingsView.safeExternalLink 错误兜底（urlString 是开发者填错的 URL）
    static func settingsAccessibilityLinkMisconfigured(_ urlString: String) -> String { String.localizedStringWithFormat(String(localized: "settingsAccessibilityLinkMisconfigured", defaultValue: "链接配置错误: %@"), urlString) }
    // DetailView — 评分显示
    static let detailNoRating = String(localized: "detailNoRating", defaultValue: "未评分")
    /// DetailView 删除照片 alert message — 带 Term 插值（Term.photo + Term.library）
    static func deletePhotoConfirmWithTerms(photo: String, library: String) -> String {
        String.localizedStringWithFormat(
            String(localized: "deletePhotoConfirmWithTerms", defaultValue: "%@将从%@中移除，文件也会被永久删除。"),
            photo, library
        )
    }
    /// SettingsView 导出质量滑杆右侧百分比显示
    static func exportQualityPercent(_ value: Int) -> String {
        String.localizedStringWithFormat(String(localized: "exportQualityPercent", defaultValue: "%lld%%"), value)
    }
    /// ActiveFiltersBar 分组 filter chip 文本 — `label · count`
    static func activeFilterChip(label: String, count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "activeFilterChip", defaultValue: "%@ · %lld"),
            label, count
        )
    }
    /// 详情面板评分星按钮 help — 当前已设的星 (点击清除)
    static func ratingCurrent(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "ratingCurrent", defaultValue: "当前 %lld 星（点击清除）"), n) }
    /// 详情面板评分星按钮 help — hover 时设的星
    static func ratingSetTo(_ n: Int) -> String { String.localizedStringWithFormat(String(localized: "ratingSetTo", defaultValue: "设为 %lld 星"), n) }
    // ActiveFiltersBar — chip tooltip
    static let activeFiltersClearAllTooltip = String(localized: "activeFiltersClearAllTooltip", defaultValue: "清除所有筛选条件")
    static let activeFiltersRemoveFilterTooltip = String(localized: "activeFiltersRemoveFilterTooltip", defaultValue: "移除此筛选")
    // ContentViewModel — titlebar 右上角 ⓘ 按钮
    static let titlebarInfoLabel = String(localized: "titlebarInfoLabel", defaultValue: "信息面板")
    static let titlebarInfoTooltipShow = String(localized: "titlebarInfoTooltipShow", defaultValue: "显示信息面板 (⌘I)")
    static let titlebarInfoTooltipHide = String(localized: "titlebarInfoTooltipHide", defaultValue: "隐藏信息面板 (⌘I)")

    // MARK: - V6.37.1: 模型枚举 displayName
    // AccentColor — 强调色 9 个 case
    static let accentColorSystem = String(localized: "accentColorSystem", defaultValue: "跟随系统")
    static let accentColorBlue = String(localized: "accentColorBlue", defaultValue: "蓝色")
    static let accentColorPurple = String(localized: "accentColorPurple", defaultValue: "紫色")
    static let accentColorPink = String(localized: "accentColorPink", defaultValue: "粉色")
    static let accentColorRed = String(localized: "accentColorRed", defaultValue: "红色")
    static let accentColorOrange = String(localized: "accentColorOrange", defaultValue: "橙色")
    static let accentColorYellow = String(localized: "accentColorYellow", defaultValue: "黄色")
    static let accentColorGreen = String(localized: "accentColorGreen", defaultValue: "绿色")
    static let accentColorGraphite = String(localized: "accentColorGraphite", defaultValue: "石墨色")

    // AppearanceMode — 外观 3 个 case
    static let appearanceModeSystem = String(localized: "appearanceModeSystem", defaultValue: "跟随系统")
    static let appearanceModeLight = String(localized: "appearanceModeLight", defaultValue: "浅色")
    static let appearanceModeDark = String(localized: "appearanceModeDark", defaultValue: "深色")

    // PhotoShape — 形状 3 个 case (filter popover / sidebar)
    static let photoShapeLandscape = String(localized: "photoShapeLandscape", defaultValue: "横图")
    static let photoShapePortrait = String(localized: "photoShapePortrait", defaultValue: "竖图")
    static let photoShapeSquare = String(localized: "photoShapeSquare", defaultValue: "方形")

    // FontScale — 字体大小 4 档
    static let fontScaleCompact = String(localized: "fontScaleCompact", defaultValue: "紧凑")
    static let fontScaleDefault = String(localized: "fontScaleDefault", defaultValue: "默认")
    static let fontScaleRelaxed = String(localized: "fontScaleRelaxed", defaultValue: "舒适")
    static let fontScaleLarge = String(localized: "fontScaleLarge", defaultValue: "超大")

    // Language — Settings picker 3 种
    static let languageZhHans = String(localized: "languageZhHans", defaultValue: "简体中文")
    static let languageZhHant = String(localized: "languageZhHant", defaultValue: "繁體中文")
    static let languageEn = String(localized: "languageEn", defaultValue: "English")

    // TrashRetentionDays — `\(rawValue) 天` (Int → %lld)
    static func trashRetentionDays(_ days: Int) -> String {
        String.localizedStringWithFormat(String(localized: "trashRetentionDays", defaultValue: "%lld 天"), days)
    }

    // ThumbnailLayoutMode — 缩略图布局 2 个 case
    static let layoutModeSquareFit = String(localized: "layoutModeSquareFit", defaultValue: "网格")
    static let layoutModeList = String(localized: "layoutModeList", defaultValue: "列表")

    // ThumbnailDensity — 缩略图密度 4 档
    static let thumbnailDensityCompact = String(localized: "thumbnailDensityCompact", defaultValue: "极小")
    static let thumbnailDensitySmall = String(localized: "thumbnailDensitySmall", defaultValue: "小")
    static let thumbnailDensityMedium = String(localized: "thumbnailDensityMedium", defaultValue: "中")
    static let thumbnailDensityLarge = String(localized: "thumbnailDensityLarge", defaultValue: "大")

    // PhotoStats — 日期分组 6 个 (其中 2 个 Int → %lld)
    static let dateSectionToday = String(localized: "dateSectionToday", defaultValue: "今天")
    static let dateSectionYesterday = String(localized: "dateSectionYesterday", defaultValue: "昨天")
    static let dateSectionThisWeek = String(localized: "dateSectionThisWeek", defaultValue: "本周")
    static let dateSectionThisMonth = String(localized: "dateSectionThisMonth", defaultValue: "本月")
    static func dateSectionMonthLabel(_ month: Int) -> String {
        String.localizedStringWithFormat(String(localized: "dateSectionMonthLabel", defaultValue: "%lld 月"), month)
    }
    static func dateSectionYearLabel(_ year: Int) -> String {
        String.localizedStringWithFormat(String(localized: "dateSectionYearLabel", defaultValue: "%lld 年"), year)
    }

    // MARK: - V6.37.2: 详情面板
    // DetailView 顶部导航按钮 .help tooltip
    static let detailPrevHelp = String(localized: "detailPrevHelp", defaultValue: "上一张 (←)")
    static let detailNextHelp = String(localized: "detailNextHelp", defaultValue: "下一张 (→)")
    // V6.54 (design polish): DetailView bigImageCard 错误态
    //   之前只显示 SF Symbol triangle — 用户看不出原因
    //   现在: caption + '在 Finder 中显示' button (跳转 photo.fileURL.dirname)
    static let detailLoadFailed = String(localized: "detailLoadFailed", defaultValue: "无法读取文件, 可能已被移动或删除")
    static let detailShowInFinder = String(localized: "detailShowInFinder", defaultValue: "在 Finder 中显示")
    // DetailView undo description (含 tag.name / filename 插值, %@)
    static func undoRemoveTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRemoveTag", defaultValue: "移除标签 %@"), tagName)
    }
    static func undoRename(_ filename: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRename", defaultValue: "重命名为 %@"), filename)
    }
    static func undoAddTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoAddTag", defaultValue: "添加标签 %@"), tagName)
    }

    // MARK: - V6.37.3: Settings + Onboarding + 快捷键速查
    // SettingsCategory enum 5 case (.library 用 Term.library)
    static let settingsCategoryGeneral = String(localized: "settingsCategoryGeneral", defaultValue: "通用")
    static let settingsCategoryAppearance = String(localized: "settingsCategoryAppearance", defaultValue: "外观")
    static let settingsCategoryAccent = String(localized: "settingsCategoryAccent", defaultValue: "强调色")
    static let settingsCategoryAbout = String(localized: "settingsCategoryAbout", defaultValue: "关于")
    // SettingsView 主视图
    static let settingsTitle = String(localized: "settingsTitle", defaultValue: "设置")
    // GeneralSettingsView — 默认排序 + 字体大小 + 默认视图
    static let settingsDefaultSortTitle = String(localized: "settingsDefaultSortTitle", defaultValue: "默认排序")
    static let settingsDefaultSortSubtitle = String(localized: "settingsDefaultSortSubtitle", defaultValue: "启动时图片按以下规则排序")
    static let settingsFontSizeTitle = String(localized: "settingsFontSizeTitle", defaultValue: "字体大小")
    static let settingsFontSizeSubtitle = String(localized: "settingsFontSizeSubtitle", defaultValue: "调整 app 内所有文字大小。macOS 没系统级 Dynamic Type 设置, 这是 in-app 入口。")
    static let settingsFontSizeInterfaceLabel = String(localized: "settingsFontSizeInterfaceLabel", defaultValue: "界面文字")
    static let settingsDefaultViewTitle = String(localized: "settingsDefaultViewTitle", defaultValue: "默认视图")
    static let settingsDefaultViewSubtitle = String(localized: "settingsDefaultViewSubtitle", defaultValue: "启动应用时的缩略图布局形状。视图模式 (网格/列表/时间线) 仍可通过 View 菜单或 ⌥1/⌥2/⌥3 快捷键切换。")
    static let settingsLanguageTitle = String(localized: "settingsLanguageTitle", defaultValue: "语言 / Language")
    static let settingsLanguageSubtitle = String(localized: "settingsLanguageSubtitle", defaultValue: "App 显示语言。需重启 app 让部分 SwiftUI 文案刷新。")
    // AppearanceSettingsView — 缩略图大小 + 外观 + 导入 + 导出
    static let settingsThumbnailSizeTitle = String(localized: "settingsThumbnailSizeTitle", defaultValue: "缩略图大小")
    static let settingsThumbnailSizeSubtitle = String(localized: "settingsThumbnailSizeSubtitle", defaultValue: "默认缩略图尺寸。拖动 slider 实时预览缩略图大小。当前会话用 toolbar 临时改的会在重启后恢复。")
    static let settingsAppearanceTitle = String(localized: "settingsAppearanceTitle", defaultValue: "外观")
    static let settingsAppearanceSubtitle = String(localized: "settingsAppearanceSubtitle", defaultValue: "应用整体外观。\u{201C}跟随系统\u{201D} 会随 macOS 切换自动调整。")
    static let settingsImportTitle = String(localized: "settingsImportTitle", defaultValue: "导入")
    static let settingsImportSubtitle = String(localized: "settingsImportSubtitle", defaultValue: "拖入或选择文件夹导入图片时的默认行为。")
    static let settingsExportTitle = String(localized: "settingsExportTitle", defaultValue: "导出")
    static let settingsExportSubtitle = String(localized: "settingsExportSubtitle", defaultValue: "导出图片时的默认格式和质量。")
    // LibrarySettingsView — 自动清理
    static let settingsAutoCleanupTitle = String(localized: "settingsAutoCleanupTitle", defaultValue: "自动清理")
    static let settingsAutoCleanupSubtitle = String(localized: "settingsAutoCleanupSubtitle", defaultValue: "删除的图片会先进入回收站，超过下面设置的天数后会被自动永久删除。")
    // AccentSettingsView — 强调色
    static let settingsAccentSectionTitle = String(localized: "settingsAccentSectionTitle", defaultValue: "强调色")
    static let settingsAccentSectionSubtitle = String(localized: "settingsAccentSectionSubtitle", defaultValue: "选择应用的主色调，影响按钮、选中状态、链接等。")
    // AboutSettingsView
    static let settingsAppInfoTitle = String(localized: "settingsAppInfoTitle", defaultValue: "应用信息")
    static let settingsLinksTitle = String(localized: "settingsLinksTitle", defaultValue: "链接")
    static let settingsCopyrightTitle = String(localized: "settingsCopyrightTitle", defaultValue: "版权")
    // V6.50: About 页 system info section — macOS 版本 + 系统语言
    static let settingsAboutSystemInfoTitle = String(localized: "settingsAboutSystemInfoTitle", defaultValue: "系统信息")
    static let settingsAboutMacOSVersionLabel = String(localized: "settingsAboutMacOSVersionLabel", defaultValue: "macOS 版本")

    // V6.70 (Onboarding removal): 删 12 onboarding* key — OnboardingView 已删
    //   保留 onboardingMarqueeTitle 复用 (MarqueeHintView.swift:23 用)
    //   名字仍叫 onboardingMarqueeTitle 是历史原因 (V6.21.0 MarqueeHintView 加时复用)
    //   改名 marqueeHintTitle 是 future cleanup — 当前跳过避免 xcstrings 14 entry 迁移
    static let onboardingMarqueeTitle = String(localized: "onboardingMarqueeTitle", defaultValue: "拖动鼠标框选多张照片")
    // V6.95.50: 框选 drag 期间 floating label 文案
    //   跟 V6.22.9 砍掉的"已选 N 张"区别: drag 实时框内 cell 数量,不是已选状态
    // V6.95.50 (P0-B): 文案从 "范围内" 改 "已选" — 配合 P0-A cell 实时变色, 视觉跟语义一致
    static let marqueeCountLabel = String(localized: "marqueeCountLabel", defaultValue: "已选")

    // KeyboardShortcutsSheet — ⌘? 速查 6 section 28 entry
    static let shortcutsSectionFile = String(localized: "shortcutsSectionFile", defaultValue: "文件")
    static let shortcutsImportImage = String(localized: "shortcutsImportImage", defaultValue: "导入图片")
    static let shortcutsNewFolder = String(localized: "shortcutsNewFolder", defaultValue: "新建文件夹")
    static let shortcutsExportSelected = String(localized: "shortcutsExportSelected", defaultValue: "导出选中")
    static let shortcutsSectionEdit = String(localized: "shortcutsSectionEdit", defaultValue: "编辑")
    static let shortcutsCopyToPasteboard = String(localized: "shortcutsCopyToPasteboard", defaultValue: "复制到剪贴板")
    static let shortcutsUndo = String(localized: "shortcutsUndo", defaultValue: "撤销")
    static let shortcutsRedo = String(localized: "shortcutsRedo", defaultValue: "重做")
    static let shortcutsSectionView = String(localized: "shortcutsSectionView", defaultValue: "视图")
    static let shortcutsViewGrid = String(localized: "shortcutsViewGrid", defaultValue: "网格视图")
    static let shortcutsViewList = String(localized: "shortcutsViewList", defaultValue: "列表视图")
    static let shortcutsViewTimeline = String(localized: "shortcutsViewTimeline", defaultValue: "时间线视图")
    static let shortcutsQuickLook = String(localized: "shortcutsQuickLook", defaultValue: "快速查看")
    static let shortcutsImmersive = String(localized: "shortcutsImmersive", defaultValue: "进入沉浸式")
    static let shortcutsSectionSidebar = String(localized: "shortcutsSectionSidebar", defaultValue: "侧栏 / 详情")
    static let shortcutsToggleSidebar = String(localized: "shortcutsToggleSidebar", defaultValue: "切换侧栏")
    static let shortcutsToggleDetail = String(localized: "shortcutsToggleDetail", defaultValue: "切换详情面板")
    static let shortcutsToggleInfo = String(localized: "shortcutsToggleInfo", defaultValue: "切换信息面板")
    static let shortcutsSectionSortFilter = String(localized: "shortcutsSectionSortFilter", defaultValue: "排序 / 筛选")
    static let shortcutsToggleSort = String(localized: "shortcutsToggleSort", defaultValue: "切换排序方向")
    static let shortcutsResetFilter = String(localized: "shortcutsResetFilter", defaultValue: "重置筛选")
    static let shortcutsFocusSearch = String(localized: "shortcutsFocusSearch", defaultValue: "聚焦搜索框")
    static let shortcutsSectionNavigation = String(localized: "shortcutsSectionNavigation", defaultValue: "导航 / 缩放")
    static let shortcutsPrevPhoto = String(localized: "shortcutsPrevPhoto", defaultValue: "上一张")
    static let shortcutsNextPhoto = String(localized: "shortcutsNextPhoto", defaultValue: "下一张")
    static let shortcutsZoomIn = String(localized: "shortcutsZoomIn", defaultValue: "放大缩略图")
    static let shortcutsZoomOut = String(localized: "shortcutsZoomOut", defaultValue: "缩小缩略图")
    static let shortcutsResetZoom = String(localized: "shortcutsResetZoom", defaultValue: "重置缩略图大小")
    static let shortcutsOpenSettings = String(localized: "shortcutsOpenSettings", defaultValue: "设置")
    // V6.64.1 (A11y): toolbar button VoiceOver help 前缀 — "快捷键: ⌘O"
    static let a11yShortcutPrefix = String(localized: "a11yShortcutPrefix", defaultValue: "快捷键")
    // V6.64.2: Help 菜单 — "在 Finder 中显示崩溃日志" (附给 bug report 用)
    static let helpRevealCrashLogs = String(localized: "helpRevealCrashLogs", defaultValue: "在 Finder 中显示崩溃日志")
    // V6.64.1 (A11y): "对 X 张照片执行操作" hint — 给 destructive action 用
    static func a11yActionOnSelectedHint(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11yActionOnSelectedHint", defaultValue: "对 %lld 张照片执行操作"), count)
    }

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
