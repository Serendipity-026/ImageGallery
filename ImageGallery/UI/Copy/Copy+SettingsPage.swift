//
//  Copy+SettingsPage.swift
//  ImageGallery
//
//  Settings pages, marquee selection, and keyboard shortcut copy.
//

import Foundation

extension Copy {
    // MARK: - Settings + Marquee + 快捷键速查
    // SettingsCategory enum 4 case (.library 用 Term.library)
    static let settingsCategoryGeneral = String(localized: "settingsCategoryGeneral", defaultValue: "通用")
    // SettingsView 主视图
    static let settingsTitle = String(localized: "settingsTitle", defaultValue: "设置")
    static let settingsCategoryViewing = String(localized: "settingsCategoryViewing", defaultValue: "查看")
    static let settingsCategoryViewingSubtitle = String(localized: "settingsCategoryViewingSubtitle", defaultValue: "缩略图、网格密度与显示偏好")
    static let settingsCategoryAdvanced = String(localized: "settingsCategoryAdvanced", defaultValue: "高级")
    static let settingsCategoryTrash = String(localized: "settingsCategoryTrash", defaultValue: "回收站")
    static let settingsCategoryRecovery = String(localized: "settingsCategoryRecovery", defaultValue: "恢复设置")
    static let settingsCategoryAdvancedSubtitle = String(localized: "settingsCategoryAdvancedSubtitle", defaultValue: "日志与诊断工具")
    static let settingsGroupInterface = String(localized: "settingsGroupInterface", defaultValue: "日常偏好")
    static let settingsGroupDefaultBehavior = String(localized: "settingsGroupDefaultBehavior", defaultValue: "默认行为")
    static let settingsGroupFileLocations = String(localized: "settingsGroupFileLocations", defaultValue: "导入与存储")
    static let settingsGroupMaintenance = String(localized: "settingsGroupMaintenance", defaultValue: "维护操作")
    static let settingsGroupDisplay = String(localized: "settingsGroupDisplay", defaultValue: "显示元素")
    static let settingsGroupThumbnails = String(localized: "settingsGroupThumbnails", defaultValue: "缩略图布局")

    // MARK: - 缩略图设置项
    static let settingsThumbnailModeTitle = String(localized: "settingsThumbnailModeTitle", defaultValue: "图库显示方式")
    static let settingsThumbnailModeSubtitle = String(localized: "settingsThumbnailModeSubtitle", defaultValue: "更改立即应用于图库。")
    static let settingsGridOnlyNote = String(localized: "settingsGridOnlyNote", defaultValue: "以下缩略图选项仅在网格显示方式下生效")
    static let settingsThumbnailRowHeightTitle = String(localized: "settingsThumbnailRowHeightTitle", defaultValue: "默认缩略图大小")
    static let settingsThumbnailRowHeightSubtitle = String(localized: "settingsThumbnailRowHeightSubtitle", defaultValue: "五档缩略图大小，范围 110–240 pt")
    static let settingsThumbnailSpacingTitle = String(localized: "settingsThumbnailSpacingTitle", defaultValue: "图片间距")
    static let settingsThumbnailSpacingSubtitle = String(localized: "settingsThumbnailSpacingSubtitle", defaultValue: "缩略图之间的间距，范围 2–16 pt")
    static let settingsThumbnailCornerRadiusTitle = String(localized: "settingsThumbnailCornerRadiusTitle", defaultValue: "照片圆角")
    static let settingsThumbnailCornerRadiusSubtitle = String(localized: "settingsThumbnailCornerRadiusSubtitle", defaultValue: "调整照片内容的圆角，不改变 cell 尺寸或点击区域")
    static let settingsThumbnailShowFilenameTitle = String(localized: "settingsThumbnailShowFilenameTitle", defaultValue: "显示文件名")
    static let settingsThumbnailShowFilenameSubtitle = String(localized: "settingsThumbnailShowFilenameSubtitle", defaultValue: "在缩略图底部显示图片文件名")
    static let settingsThumbnailShowKindBadgesTitle = String(localized: "settingsThumbnailShowKindBadgesTitle", defaultValue: "显示类型角标")
    static let settingsThumbnailShowKindBadgesSubtitle = String(localized: "settingsThumbnailShowKindBadgesSubtitle", defaultValue: "在网格缩略图右上角显示视频、音频、文档或网页类型；关闭后全部隐藏。")
    static let settingsThumbnailShowImageKindBadgesTitle = String(localized: "settingsThumbnailShowImageKindBadgesTitle", defaultValue: "图片也显示类型角标")
    static let settingsThumbnailShowImageKindBadgesSubtitle = String(localized: "settingsThumbnailShowImageKindBadgesSubtitle", defaultValue: "默认只标注视频、音频、文档和网页；打开后图片右上角也会显示「图片」。")
    static let settingsThumbnailAsyncCacheTitle = String(localized: "settingsThumbnailAsyncCacheTitle", defaultValue: "异步缩略图缓存")
    static let settingsThumbnailAsyncCacheSubtitle = String(localized: "settingsThumbnailAsyncCacheSubtitle", defaultValue: "启用后缩略图异步生成, 滚动更流畅; 关闭后立即同步生成 (旧设备可能更稳定)")
    static let settingsShowAdvancedSettingsTitle = String(localized: "settingsShowAdvancedSettingsTitle", defaultValue: "显示高级设置")
    static let settingsShowAdvancedSettingsSubtitle = String(localized: "settingsShowAdvancedSettingsSubtitle", defaultValue: "在所有设置分类中显示缓存与诊断控制。它们通常只在排查问题或调整性能时需要。")
    static let settingsThumbnailCacheQualityTitle = String(localized: "settingsThumbnailCacheQualityTitle", defaultValue: "缓存质量")
    static let settingsThumbnailCacheQualitySubtitle = String(localized: "settingsThumbnailCacheQualitySubtitle", defaultValue: "控制缩略图缓存的像素精度。高质量会占用更多磁盘空间，并可能增加首次显示时的解码开销；日常使用推荐“中”。")
    static let settingsThumbnailCacheQualityLow = String(localized: "settingsThumbnailCacheQualityLow", defaultValue: "低")
    static let settingsThumbnailCacheQualityMedium = String(localized: "settingsThumbnailCacheQualityMedium", defaultValue: "中")
    static let settingsThumbnailCacheQualityHigh = String(localized: "settingsThumbnailCacheQualityHigh", defaultValue: "高")

    // MARK: - 大图查看设置项
    static let settingsViewerSettingsGroup = String(localized: "viewerSettingsGroup", defaultValue: "大图查看")
    static let settingsViewerFilmstripVisibilityTitle = String(localized: "viewerFilmstripVisibilityTitle", defaultValue: "默认显示胶片带")
    static let settingsViewerFilmstripVisibilitySubtitle = String(localized: "viewerFilmstripVisibilitySubtitle", defaultValue: "可在大图页按 T 随时显示或隐藏")
    static let settingsViewerStartsFocusedTitle = String(localized: "viewerStartsFocusedTitle", defaultValue: "进入大图时隐藏侧栏")
    static let settingsViewerStartsFocusedSubtitle = String(localized: "viewerStartsFocusedSubtitle", defaultValue: "优先留出照片画布；仍可通过窗口左上角的侧栏按钮随时显示导航")
    static let settingsViewerFilmstripDensityTitle = String(localized: "viewerFilmstripDensityTitle", defaultValue: "胶片带密度")
    static let settingsViewerFilmstripDensitySubtitle = String(localized: "viewerFilmstripDensitySubtitle", defaultValue: "按住 Shift 可临时切换到舒展显示")
    static let settingsSlideshowIntervalTitle = String(localized: "slideshowIntervalTitle", defaultValue: "幻灯片间隔")
    static let settingsSlideshowIntervalSubtitle = String(localized: "slideshowIntervalSubtitle", defaultValue: "自动播放时每张照片停留的时间")
    static let slideshowIntervalOneSecond = String(localized: "slideshowIntervalOneSecond", defaultValue: "1 秒")
    static let slideshowIntervalThreeSeconds = String(localized: "slideshowIntervalThreeSeconds", defaultValue: "3 秒")
    static let slideshowIntervalFiveSeconds = String(localized: "slideshowIntervalFiveSeconds", defaultValue: "5 秒")
    static let slideshowIntervalTenSeconds = String(localized: "slideshowIntervalTenSeconds", defaultValue: "10 秒")

    // MARK: - 导入设置项
    static let settingsImportReadEXIFTitle = String(localized: "settingsImportReadEXIFTitle", defaultValue: "读取 EXIF")
    static let settingsImportReadEXIFSubtitle = String(localized: "settingsImportReadEXIFSubtitle", defaultValue: "导入时读取图片 EXIF 元数据 (拍摄时间、相机、镜头等)。关闭后无法使用 EXIF 时间排序")
    static let settingsImportAutoGenerateTitle = String(localized: "settingsImportAutoGenerateTitle", defaultValue: "导入时生成缩略图")
    static let settingsImportAutoGenerateSubtitle = String(localized: "settingsImportAutoGenerateSubtitle", defaultValue: "导入时立即为新图片生成缩略图缓存。关闭后首次打开图片时才生成")
    static let settingsImportSkipDuplicatesTitle = String(localized: "settingsImportSkipDuplicatesTitle", defaultValue: "跳过重复图片")
    static let settingsImportSkipDuplicatesSubtitle = String(localized: "settingsImportSkipDuplicatesSubtitle", defaultValue: "基于文件 hash 自动跳过已存在的图片, 避免重复导入")
    static let settingsImportTimeSourceTitle = String(localized: "settingsImportTimeSourceTitle", defaultValue: "默认时间来源")
    static let settingsImportTimeSourceSubtitle = String(localized: "settingsImportTimeSourceSubtitle", defaultValue: "图片在 app 内显示的时间来源。EXIF 拍摄时间最准确")
    static let settingsImportTimeSourceEXIF = String(localized: "settingsImportTimeSourceEXIF", defaultValue: "EXIF 拍摄时间")
    static let settingsImportTimeSourceCreatedAt = String(localized: "settingsImportTimeSourceCreatedAt", defaultValue: "文件创建时间")
    static let settingsImportTimeSourceImportedAt = String(localized: "settingsImportTimeSourceImportedAt", defaultValue: "导入时间")

    // MARK: - 高级设置项
    static let settingsAdvancedClearCache = String(localized: "settingsAdvancedClearCache", defaultValue: "清理缩略图缓存")
    static let settingsAdvancedClearCacheSubtitle = String(localized: "settingsAdvancedClearCacheSubtitle", defaultValue: "删除所有已生成的缩略图缓存文件。下次打开图片时会重新生成")
    static let settingsAdvancedRebuildThumbs = String(localized: "settingsAdvancedRebuildThumbs", defaultValue: "重建缩略图缓存")
    static let settingsAdvancedRebuildThumbsSubtitle = String(localized: "settingsAdvancedRebuildThumbsSubtitle", defaultValue: "清空缓存后立即按当前质量设置重新生成所有缩略图 (耗时较长)")
    static let settingsAdvancedRebuildIndex = String(localized: "settingsAdvancedRebuildIndex", defaultValue: "重建数据库索引")
    static let settingsAdvancedRebuildIndexSubtitle = String(localized: "settingsAdvancedRebuildIndexSubtitle", defaultValue: "重新扫描图库目录, 同步数据库与文件系统状态 (修复缺失/孤立条目)")
    static let settingsAdvancedOpenLogs = String(localized: "settingsAdvancedOpenLogs", defaultValue: "打开日志目录")
    static let settingsAdvancedOpenLogsSubtitle = String(localized: "settingsAdvancedOpenLogsSubtitle", defaultValue: "在 Finder 中显示 app 日志目录, 供 bug 报告时附带")
    static let settingsBackupTitle = String(localized: "settingsBackupTitle", defaultValue: "备份与恢复")
    static let settingsBrowserHelpTitle = String(localized: "settingsBrowserHelpTitle", defaultValue: "使用与反馈")
    static let settingsBrowserHelpDetail = String(localized: "settingsBrowserHelpDetail", defaultValue: "查看安装步骤或报告问题。")
    static let settingsBackupRowTitle = String(localized: "settingsBackupRowTitle", defaultValue: "创建备份")
    static let settingsRestoreRowTitle = String(localized: "settingsRestoreRowTitle", defaultValue: "从备份恢复图库")
    static let settingsBackupSubtitle = String(localized: "settingsBackupSubtitle", defaultValue: "保存当前图库的完整副本并校验。")
    static let settingsCreateBackup = String(localized: "settingsCreateBackup", defaultValue: "创建备份…")
    static let settingsRestoreBackup = String(localized: "settingsRestoreBackup", defaultValue: "恢复备份…")
    static let settingsCancelBackup = String(localized: "settingsCancelBackup", defaultValue: "取消")
    static let settingsBackupComplete = String(localized: "settingsBackupComplete", defaultValue: "图库备份已创建并通过校验。")
    static let settingsBackupCancelled = String(localized: "settingsBackupCancelled", defaultValue: "备份已取消，未创建可用的备份包。")
    static let settingsRestoreConfirmTitle = String(localized: "settingsRestoreConfirmTitle", defaultValue: "恢复此图库备份？")
    static let settingsRestoreConfirmMessage = String(localized: "settingsRestoreConfirmMessage", defaultValue: "ImageGallery 将退出，在下次启动时校验并恢复备份。当前图库只会在新图库完整就绪后被替换。")
    static let settingsRestoreAndQuit = String(localized: "settingsRestoreAndQuit", defaultValue: "退出并恢复")
    static let settingsRestoreComplete = String(localized: "settingsRestoreComplete", defaultValue: "图库已安全恢复。")
    static let settingsRestoreValidationCancelled = String(localized: "settingsRestoreValidationCancelled", defaultValue: "已取消恢复前校验，当前图库未发生更改。")
    static let settingsRestoreLibraryOnly = String(
        localized: "settingsRestoreLibraryOnly",
        defaultValue: "图库已恢复，但部分偏好设置未能恢复。"
    )
    static let settingsRestoreVerifying = String(
        localized: "settingsRestoreVerifying",
        defaultValue: "正在校验备份…"
    )

    // MARK: - 通用与图库设置项
    static let settingsDefaultStartupViewTitle = String(localized: "settingsDefaultStartupViewTitle", defaultValue: "启动时默认视图")
    static let settingsDefaultStartupViewSubtitle = String(localized: "settingsDefaultStartupViewSubtitle", defaultValue: "app 启动时使用的图库显示方式。仍可通过“视图”菜单或 ⌥1/⌥2 切换")

    static let settingsLibrarySaveLocationTitle = String(localized: "settingsLibrarySaveLocationTitle", defaultValue: "默认导入文件夹")
    static let settingsLibrarySaveLocationSubtitle = String(localized: "settingsLibrarySaveLocationSubtitle", defaultValue: "执行导入时优先读取该文件夹；清除后恢复为每次选择文件")
    static let settingsLibraryCopyOnImportTitle = String(localized: "settingsLibraryCopyOnImportTitle", defaultValue: "导入时复制原图")
    static let settingsLibraryCopyOnImportSubtitle = String(localized: "settingsLibraryCopyOnImportSubtitle", defaultValue: "导入时复制原图到 app 图库目录 (推荐)。关闭后只在数据库中引用原路径, 删除/移动原文件会导致图片丢失")
    static let settingsLibraryKeepOriginalPathTitle = String(localized: "settingsLibraryKeepOriginalPathTitle", defaultValue: "保留原始文件路径")
    static let settingsLibraryKeepOriginalPathSubtitle = String(localized: "settingsLibraryKeepOriginalPathSubtitle", defaultValue: "导入后保留原文件的访问路径 (即使已复制到图库)。适用于想同时管理两个位置的用户")
    static let settingsLibraryDetectMissingTitle = String(localized: "settingsLibraryDetectMissingTitle", defaultValue: "检测缺失文件")
    static let settingsLibraryDetectMissingSubtitle = String(localized: "settingsLibraryDetectMissingSubtitle", defaultValue: "启动时扫描图库, 检测数据库中引用但磁盘上不存在的文件, 标记为缺失")

    // GeneralSettingsView — 默认排序 + 字体大小 + 默认视图
    static let settingsDefaultSortTitle = String(localized: "settingsDefaultSortTitle", defaultValue: "默认排序")
    static let settingsDefaultSortSubtitle = String(localized: "settingsDefaultSortSubtitle", defaultValue: "更改立即应用于图库。")
    static let settingsFontSizeTitle = String(localized: "settingsFontSizeTitle", defaultValue: "字体大小")
    static let settingsFontSizeSubtitle = String(localized: "settingsFontSizeSubtitle", defaultValue: "调整 app 内所有文字大小。macOS 没系统级 Dynamic Type 设置, 这是 in-app 入口。")
    static let settingsFontSizeInterfaceLabel = String(localized: "settingsFontSizeInterfaceLabel", defaultValue: "界面文字")
    static let settingsDefaultViewTitle = String(localized: "settingsDefaultViewTitle", defaultValue: "默认视图")
    static let settingsDefaultViewSubtitle = String(localized: "settingsDefaultViewSubtitle", defaultValue: "启动应用时的图库显示方式。网格和列表可通过“视图”菜单或 ⌥1/⌥2 快捷键切换。")
    static let settingsLanguageTitle = String(localized: "settingsLanguageTitle", defaultValue: "语言 / Language")
    static let settingsLanguageSubtitle = String(localized: "settingsLanguageSubtitle", defaultValue: "保存后在下次启动时生效，确保主窗口、设置和菜单使用同一语言。")
    // AppearanceSettingsView — 外观 + 导入 + 导出
    static let settingsAppearanceTitle = String(localized: "settingsAppearanceTitle", defaultValue: "外观")
    static let settingsAppearanceSubtitle = String(localized: "settingsAppearanceSubtitle", defaultValue: "\u{201C}跟随系统\u{201D}会随 macOS 自动切换。")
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
    static let settingsAboutSystemInfoTitle = String(localized: "settingsAboutSystemInfoTitle", defaultValue: "系统信息")
    static let settingsAboutMacOSVersionLabel = String(localized: "settingsAboutMacOSVersionLabel", defaultValue: "macOS 版本")

    // MARK: - Marquee selection
    static let onboardingMarqueeTitle = String(localized: "onboardingMarqueeTitle", defaultValue: "拖动鼠标框选多张照片")
    static let marqueeCountLabel = String(localized: "marqueeCountLabel", defaultValue: "已选")
    static let marqueeAddLabel = String(localized: "marqueeAddLabel", defaultValue: "添加")
    static let marqueeRemoveLabel = String(localized: "marqueeRemoveLabel", defaultValue: "减选")

    // KeyboardShortcutsSheet — ⌘? 速查
    static let shortcutsSectionFile = String(localized: "shortcutsSectionFile", defaultValue: "文件")
    static let shortcutsImportImage = String(localized: "shortcutsImportImage", defaultValue: "导入图片")
    static let shortcutsNewFolder = String(localized: "shortcutsNewFolder", defaultValue: "新建文件夹")
    static let shortcutsExportSelected = String(localized: "shortcutsExportSelected", defaultValue: "导出选中")
    static let shortcutsSectionEdit = String(localized: "shortcutsSectionEdit", defaultValue: "编辑")
    static let shortcutsCopyToPasteboard = String(localized: "shortcutsCopyToPasteboard", defaultValue: "复制到剪贴板")
    static let shortcutsUndo = String(localized: "shortcutsUndo", defaultValue: "撤销")
    static let shortcutsRedo = String(localized: "shortcutsRedo", defaultValue: "重做")
    static let shortcutsSectionOrganize = String(localized: "shortcutsSectionOrganize", defaultValue: "整理")
    static let shortcutsSelectAll = String(localized: "shortcutsSelectAll", defaultValue: "全选当前照片")
    static let shortcutsDeselectAll = String(localized: "shortcutsDeselectAll", defaultValue: "取消选择")
    static let shortcutsSetRating = String(localized: "shortcutsSetRating", defaultValue: "设置评分")
    static let shortcutsMoveToRecycleBin = String(localized: "shortcutsMoveToRecycleBin", defaultValue: "移到回收站")
    static let shortcutsSectionView = String(localized: "shortcutsSectionView", defaultValue: "视图")
    static let shortcutsViewGrid = String(localized: "shortcutsViewGrid", defaultValue: "网格视图")
    static let shortcutsViewList = String(localized: "shortcutsViewList", defaultValue: "列表视图")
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
    static let a11yShortcutPrefix = String(localized: "a11yShortcutPrefix", defaultValue: "快捷键")
    static let helpRevealCrashLogs = String(localized: "helpRevealCrashLogs", defaultValue: "在 Finder 中显示崩溃日志")
    static let settingsBackupAlreadyRunning = String(
        localized: "settingsBackupAlreadyRunning",
        defaultValue: "已有图库备份正在进行中。"
    )
    static func a11yActionOnSelectedHint(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "a11yActionOnSelectedHint", defaultValue: "对 %lld 张照片执行操作"), count)
    }
}
