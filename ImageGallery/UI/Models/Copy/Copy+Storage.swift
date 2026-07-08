//
//  Copy+Storage.swift
//  ImageGallery
//
//  V6.136.2: 抽 Copy 段 V6.08 启动失败 + V6.12.15 + V6.12.18 (Storage / Settings 启动文案) → Copy+Storage.swift
//    跟 V6.41 Copy+Core / V6.136.1 Copy+EmptyState 范式一致
//    抽 3 段 (L45-L132, 88 行) — 都是 storage 启动 / settings view / contentview 启动相关
//    V6.08 ModelContainer 启动失败 + V6.12.15 Settings 启动 + V6.12.18 Settings 硬编码入库
//    0 业务逻辑改动, 0 调用方变化 (Copy.databaseInitFailed / Copy.activeFiltersXxx 等直接访问 OK)
//
//  关联字段:
//    - ModelContainer (ImageGalleryApp) — Copy.databaseInitFailed / databaseInitReset 等
//    - SettingsView / KeyboardShortcutsSheet (Views/Settings/) — Copy.appName / Copy.builtWithStack 等
//    - ImageGalleryApp — Copy.appName / Copy.builtWithStack 等
//    - ActiveFiltersBar (Views/Grid/) — Copy.activeFiltersXxx 系列
//    - ContentViewModel — Copy.titlebarInfoLabel / titlebarInfoTooltipShow 等
//
//  段范围: L45-L132 (V6.08 启动失败 + V6.12.15 + V6.12.18, 88 行)
//  其他段保留主 file: V6.37.1-9 全段
//

import Foundation

extension Copy {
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
    // V6.P6.3 (Phase 6 settings 打磨, 2026-07-07): 数据文件夹 location row — 显示 + 在 Finder 中显示
    //   范式: macOS Sonoma+ Photos 真版 Settings > General > Library Location 显示完整路径 + "Show in Finder" 按钮
    static let settingsDataLocationTitle = String(localized: "settingsDataLocationTitle", defaultValue: "数据文件夹")
    static let settingsDataLocationSubtitle = String(localized: "settingsDataLocationSubtitle", defaultValue: "图片、缩略图、数据库存储位置")
    static let settingsShowInFinder = String(localized: "settingsShowInFinder", defaultValue: "在 Finder 中显示")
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
}
