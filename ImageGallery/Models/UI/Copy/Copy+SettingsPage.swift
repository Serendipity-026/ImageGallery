//
//  Copy+SettingsPage.swift
//  ImageGallery
//
//  V6.146.2: 抽 Copy Settings 真正段 → Copy+SettingsPage.swift
//    V6.37.3: Settings + Onboarding + 快捷键速查 (89 行, 跟 SettingsView / KeyboardShortcutsSheet 配对)
//      - SettingsCategory 4 case (General / Appearance / Accent / About)
//      - SettingsView 主标题 (settingsTitle)
//      - GeneralSettingsView (默认排序 + 字体大小 + 默认视图 + 语言)
//      - AppearanceSettingsView (缩略图大小 + 外观 + 导入 + 导出 + 自动清理 + 强调色)
//      - AboutSettingsView (应用信息 + 链接 + 版权 + 系统信息)
//      - MarqueeHintView (onboardingMarqueeTitle 复用) + marqueeCountLabel
//      - KeyboardShortcutsSheet 6 section 28 entry (File / Edit / View)
//    之前在 Copy+Settings.swift (跟 8 个 MARK 段同 file, V6.146.1 抽走 Detail)
//    抽出理由: V6.37.3 89 行独立成 file — 命名"SettingsPage" 跟 Copy+Settings (file 名误导) 区分, 本 file 才是真正 Settings 微文案
//    范式: enum Copy extension (跟 V6.146.1 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.settingsXxx / Copy.shortcutsXxx / Copy.onboardingMarqueeTitle / Copy.marqueeCountLabel 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - SettingsView (Views/Settings) — settingsTitle / settingsCategoryXxx / settingsXxx 配对
//    - GeneralSettingsView / AppearanceSettingsView / AccentSettingsView / AboutSettingsView (Views/Settings) — 各 section title/subtitle 配对
//    - KeyboardShortcutsSheet (Views/Settings) — shortcutsXxx 配对
//    - MarqueeHintView (Views) — onboardingMarqueeTitle 复用 (V6.70 删 OnboardingView 后保留)
//    - FilterPopover — marqueeCountLabel 配对 (drag 期间 floating label)
//

import Foundation

extension Copy {
    // MARK: - V6.37.3: Settings + Onboarding + 快捷键速查
    // SettingsCategory enum 5 case (.library 用 Term.library)
    static let settingsCategoryGeneral = String(localized: "settingsCategoryGeneral", defaultValue: "通用")
    static let settingsCategoryAppearance = String(localized: "settingsCategoryAppearance", defaultValue: "外观")
    static let settingsCategoryAccent = String(localized: "settingsCategoryAccent", defaultValue: "强调色")
    static let settingsCategoryAbout = String(localized: "settingsCategoryAbout", defaultValue: "关于")
    // SettingsView 主视图
    static let settingsTitle = String(localized: "settingsTitle", defaultValue: "设置")
    // V6.299: 新 3 category title/subtitle (P0 大重构 — 替代 appearance/language/about)
    static let settingsCategoryThumbnail = String(localized: "settingsCategoryThumbnail", defaultValue: "缩略图")
    static let settingsCategoryThumbnailSubtitle = String(localized: "settingsCategoryThumbnailSubtitle", defaultValue: "缩略图显示大小、间距、圆角、缓存等布局选项")
    static let settingsCategoryImport = String(localized: "settingsCategoryImport", defaultValue: "导入")
    static let settingsCategoryImportSubtitle = String(localized: "settingsCategoryImportSubtitle", defaultValue: "导入图片时的默认行为 (EXIF、去重、时间来源)")
    static let settingsCategoryAdvanced = String(localized: "settingsCategoryAdvancedSubtitle", defaultValue: "高级")
    static let settingsCategoryAdvancedSubtitle = String(localized: "settingsCategoryAdvancedSubtitle", defaultValue: "清理缓存、重建索引等维护操作")

    // V6.299: 缩略图分类 8 设置项
    static let settingsThumbnailModeTitle = String(localized: "settingsThumbnailModeTitle", defaultValue: "缩略图模式")
    static let settingsThumbnailModeSubtitle = String(localized: "settingsThumbnailModeSubtitle", defaultValue: "本软件默认使用原始比例缩略图模式")
    static let settingsThumbnailRowHeightTitle = String(localized: "settingsThumbnailRowHeightTitle", defaultValue: "默认行高")
    static let settingsThumbnailRowHeightSubtitle = String(localized: "settingsThumbnailRowHeightSubtitle", defaultValue: "缩略图基础行高, 范围 100-260 px")
    static let settingsThumbnailSpacingTitle = String(localized: "settingsThumbnailSpacingTitle", defaultValue: "图片间距")
    static let settingsThumbnailSpacingSubtitle = String(localized: "settingsThumbnailSpacingSubtitle", defaultValue: "缩略图之间的间距, 范围 2-16 pt")
    static let settingsThumbnailCornerRadiusTitle = String(localized: "settingsThumbnailCornerRadiusTitle", defaultValue: "缩略图圆角")
    static let settingsThumbnailCornerRadiusSubtitle = String(localized: "settingsThumbnailCornerRadiusSubtitle", defaultValue: "缩略图圆角半径, 范围 0-16 pt")
    static let settingsThumbnailShowFilenameTitle = String(localized: "settingsThumbnailShowFilenameTitle", defaultValue: "显示文件名")
    static let settingsThumbnailShowFilenameSubtitle = String(localized: "settingsThumbnailShowFilenameSubtitle", defaultValue: "在缩略图底部显示图片文件名")
    static let settingsThumbnailShowFavoriteBadgeTitle = String(localized: "settingsThumbnailShowFavoriteBadgeTitle", defaultValue: "显示收藏角标")
    static let settingsThumbnailShowFavoriteBadgeSubtitle = String(localized: "settingsThumbnailShowFavoriteBadgeSubtitle", defaultValue: "在缩略图右上角显示收藏心形角标")
    static let settingsThumbnailAsyncCacheTitle = String(localized: "settingsThumbnailAsyncCacheTitle", defaultValue: "异步缩略图缓存")
    static let settingsThumbnailAsyncCacheSubtitle = String(localized: "settingsThumbnailAsyncCacheSubtitle", defaultValue: "启用后缩略图异步生成, 滚动更流畅; 关闭后立即同步生成 (旧设备可能更稳定)")
    static let settingsThumbnailCacheQualityTitle = String(localized: "settingsThumbnailCacheQualityTitle", defaultValue: "缓存质量")
    static let settingsThumbnailCacheQualitySubtitle = String(localized: "settingsThumbnailCacheQualitySubtitle", defaultValue: "缩略图缓存的像素精度。低: 256pt (省磁盘) / 中: 512pt (默认, 平衡) / 高: 1024pt (Retina 大屏)")
    static let settingsThumbnailCacheQualityLow = String(localized: "settingsThumbnailCacheQualityLow", defaultValue: "低")
    static let settingsThumbnailCacheQualityMedium = String(localized: "settingsThumbnailCacheQualityMedium", defaultValue: "中")
    static let settingsThumbnailCacheQualityHigh = String(localized: "settingsThumbnailCacheQualityHigh", defaultValue: "高")

    // V6.299: 导入分类 4 设置项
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

    // V6.299: 高级分类 4 action + 通用 header
    static let settingsAdvancedClearCache = String(localized: "settingsAdvancedClearCache", defaultValue: "清理缩略图缓存")
    static let settingsAdvancedClearCacheSubtitle = String(localized: "settingsAdvancedClearCacheSubtitle", defaultValue: "删除所有已生成的缩略图缓存文件。下次打开图片时会重新生成")
    static let settingsAdvancedRebuildThumbs = String(localized: "settingsAdvancedRebuildThumbs", defaultValue: "重建缩略图缓存")
    static let settingsAdvancedRebuildThumbsSubtitle = String(localized: "settingsAdvancedRebuildThumbsSubtitle", defaultValue: "清空缓存后立即按当前质量设置重新生成所有缩略图 (耗时较长)")
    static let settingsAdvancedRebuildIndex = String(localized: "settingsAdvancedRebuildIndex", defaultValue: "重建数据库索引")
    static let settingsAdvancedRebuildIndexSubtitle = String(localized: "settingsAdvancedRebuildIndexSubtitle", defaultValue: "重新扫描图库目录, 同步数据库与文件系统状态 (修复缺失/孤立条目)")
    static let settingsAdvancedOpenLogs = String(localized: "settingsAdvancedOpenLogs", defaultValue: "打开日志目录")
    static let settingsAdvancedOpenLogsSubtitle = String(localized: "settingsAdvancedOpenLogsSubtitle", defaultValue: "在 Finder 中显示 app 日志目录, 供 bug 报告时附带")

    // V6.299: 通用 (General) — 简化: 启动默认值 + 双击行为 + 恢复默认
    static let settingsDefaultStartupViewTitle = String(localized: "settingsDefaultStartupViewTitle", defaultValue: "启动时默认视图")
    static let settingsDefaultStartupViewSubtitle = String(localized: "settingsDefaultStartupViewSubtitle", defaultValue: "app 启动时使用的缩略图布局。仍可通过 View 菜单或 ⌥1/⌥2/⌥3 切换")
    // settingsDoubleClickTitle/Subtitle 已有 — Copy+ImportLocation.swift L42-43, 不重复声明

    // V6.299: 图库分类 4 设置项 (V6.39.0 既有 + V6.299 扩展)
    static let settingsLibrarySaveLocationTitle = String(localized: "settingsLibrarySaveLocationTitle", defaultValue: "图库保存位置")
    static let settingsLibrarySaveLocationSubtitle = String(localized: "settingsLibrarySaveLocationSubtitle", defaultValue: "新导入图片保存到哪个文件夹。修改后需要重启 app 让部分缓存生效")
    static let settingsLibraryCopyOnImportTitle = String(localized: "settingsLibraryCopyOnImportTitle", defaultValue: "导入时复制原图")
    static let settingsLibraryCopyOnImportSubtitle = String(localized: "settingsLibraryCopyOnImportSubtitle", defaultValue: "导入时复制原图到 app 图库目录 (推荐)。关闭后只在数据库中引用原路径, 删除/移动原文件会导致图片丢失")
    static let settingsLibraryKeepOriginalPathTitle = String(localized: "settingsLibraryKeepOriginalPathTitle", defaultValue: "保留原始文件路径")
    static let settingsLibraryKeepOriginalPathSubtitle = String(localized: "settingsLibraryKeepOriginalPathSubtitle", defaultValue: "导入后保留原文件的访问路径 (即使已复制到图库)。适用于想同时管理两个位置的用户")
    static let settingsLibraryDetectMissingTitle = String(localized: "settingsLibraryDetectMissingTitle", defaultValue: "检测缺失文件")
    static let settingsLibraryDetectMissingSubtitle = String(localized: "settingsLibraryDetectMissingSubtitle", defaultValue: "启动时扫描图库, 检测数据库中引用但磁盘上不存在的文件, 标记为缺失")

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
}
