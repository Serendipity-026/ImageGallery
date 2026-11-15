//
//  Copy+Storage.swift
//  ImageGallery
//
//  Storage startup, settings, active-filter, and detail copy.
//

import Foundation

extension Copy {
    static let libraryInUseTitle = String(localized: "libraryInUseTitle", defaultValue: "图库正在使用中")
    static let libraryInUseMessage = String(localized: "libraryInUseMessage", defaultValue: "另一个 ImageGallery 进程正在使用此图库。请先退出另一个实例，再重试。当前图库未被修改。")
    static let libraryLockFailedTitle = String(localized: "libraryLockFailedTitle", defaultValue: "无法取得图库访问权限")
    static let libraryLockFailedMessage = String(localized: "libraryLockFailedMessage", defaultValue: "无法安全锁定图库。请检查数据目录的权限，然后重试。当前图库未被修改。")
    // MARK: - ModelContainer 启动失败
    /// ModelContainer.init 失败时显示的全屏错误页文案
    static let databaseInitFailed = String(localized: "databaseInitFailed", defaultValue: "图库无法启动")
    static let databaseInitFailedHint = String(localized: "databaseInitFailedHint", defaultValue: "SwiftData 存储损坏，或当前版本不兼容旧数据库。")
    static let databaseInitReset = String(localized: "databaseInitReset", defaultValue: "重置数据库（删除本地所有数据）")
    static let databaseInitQuit = String(localized: "databaseInitQuit", defaultValue: "退出")
    static let databaseInitResetConfirm = String(localized: "databaseInitResetConfirm", defaultValue: "重置会永久删除所有照片记录、文件夹、标签和回收站。导入的原图文件不会删除（仍在 Finder 里）。确定要继续吗？")
    static let databaseInitResetSuccess = String(localized: "databaseInitResetSuccess", defaultValue: "数据库已重置")
    static let storeStartupFailedTitle = String(localized: "storeStartupFailedTitle", defaultValue: "无法启动 ImageGallery")
    static func storeStartupFailedMessage(error: String, path: String) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "storeStartupFailedMessage",
                defaultValue: "无法打开图库数据库；为保护数据，ImageGallery 没有修改、移动或重置任何文件。\n\n错误: %@\n\n数据库位置：%@\n\n请先备份该目录、检查磁盘和权限，或联系支持人员。"
            ),
            error,
            path
        )
    }
    static let permanentDeletionUnsavedPhoto = String(localized: "permanentDeletionUnsavedPhoto", defaultValue: "所选照片仍有未保存的修改，无法安全永久删除。")
    static let permanentDeletionMissingPhoto = String(localized: "permanentDeletionMissingPhoto", defaultValue: "所选照片已不在数据库中，无法安全永久删除。")
    static let importProgressIndeterminateTitle = String(localized: "importProgressIndeterminateTitle", defaultValue: "ImageGallery — 导入中…")
    static func importProgressTitle(current: Int, total: Int, percent: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "importProgressTitle", defaultValue: "ImageGallery — 导入中 %1$lld/%2$lld (%3$lld%%)"),
            current,
            total,
            percent
        )
    }

    // MARK: - Settings and app chrome
    /// About 页面 app 名
    static let appName = String(localized: "appName", defaultValue: "ImageGallery")
    /// About 页面 credit
    static let builtWithStack = String(localized: "builtWithStack", defaultValue: "Built with SwiftUI + SwiftData")
    /// KeyboardShortcutsSheet 标题
    static let keyboardShortcutsTitle = String(localized: "keyboardShortcutsTitle", defaultValue: "Keyboard Shortcuts")
    /// 通用 "Done" 按钮
    /// 其他 sheet 关闭按钮 (rename dialog / delete confirm / add tag) 也复用
    static let done = String(localized: "done", defaultValue: "Done")
    /// Help 菜单 "Keyboard Shortcuts…" 项
    static let keyboardShortcutsMenu = String(localized: "keyboardShortcutsMenu", defaultValue: "Keyboard Shortcuts…")

    // SettingsView — toolbar 按钮
    static let settingsResetAll = String(localized: "settingsResetAll", defaultValue: "恢复全部为默认")
    static let settingsDataLocationTitle = String(localized: "settingsDataLocationTitle", defaultValue: "数据文件夹")
    static let settingsDataLocationSubtitle = String(localized: "settingsDataLocationSubtitle", defaultValue: "图片、缩略图、数据库存储位置")
    static let settingsShowInFinder = String(localized: "settingsShowInFinder", defaultValue: "在 Finder 中显示")
    static let settingsResetAllLabel = String(localized: "settingsResetAllLabel", defaultValue: "所有偏好设置")
    static let settingsResetAllTooltip = String(localized: "settingsResetAllTooltip", defaultValue: "恢复全部设置为默认")
    static let settingsResetConfirmTitle = String(localized: "settingsResetConfirmTitle", defaultValue: "恢复全部为默认？")
    static let settingsResetConfirmMessage = String(localized: "settingsResetConfirmMessage", defaultValue: "这将清空你所有的偏好设置（默认排序、视图模式、缩略图大小、外观模式等）。")
    static let settingsResetConfirmAction = String(localized: "settingsResetConfirmAction", defaultValue: "恢复默认")
    static let settingsResetAllComplete = String(localized: "settingsResetAllComplete", defaultValue: "已恢复全部偏好设置")
    static let settingsResetViewingLabel = String(localized: "settingsResetViewingLabel", defaultValue: "查看设置")
    static let settingsResetViewingDescription = String(localized: "settingsResetViewingDescription", defaultValue: "恢复缩略图、显示、缓存和胶片带偏好；不会影响照片或图库。")
    static let settingsResetViewingAction = String(localized: "settingsResetViewingAction", defaultValue: "恢复查看设置")
    static let settingsResetViewingConfirmTitle = String(localized: "settingsResetViewingConfirmTitle", defaultValue: "恢复查看设置为默认？")
    static let settingsResetViewingConfirmMessage = String(localized: "settingsResetViewingConfirmMessage", defaultValue: "这将恢复缩略图、显示、缓存和胶片带偏好。不会影响照片、图库数据库、备份或回收站。")
    static let settingsResetViewingComplete = String(localized: "settingsResetViewingComplete", defaultValue: "已恢复查看设置")
    static let settingsResetLibraryLabel = String(localized: "settingsResetLibraryLabel", defaultValue: "图库偏好")
    static let settingsResetLibraryDescription = String(localized: "settingsResetLibraryDescription", defaultValue: "恢复导入位置及图库行为偏好；不会影响照片、数据库、备份或回收站。")
    static let settingsResetLibraryAction = String(localized: "settingsResetLibraryAction", defaultValue: "恢复图库偏好")
    static let settingsResetLibraryConfirmTitle = String(localized: "settingsResetLibraryConfirmTitle", defaultValue: "恢复图库偏好为默认？")
    static let settingsResetLibraryConfirmMessage = String(localized: "settingsResetLibraryConfirmMessage", defaultValue: "这将清除默认导入文件夹，并恢复导入与图库行为偏好。不会影响照片、图库数据库、备份或回收站。")
    static let settingsResetLibraryComplete = String(localized: "settingsResetLibraryComplete", defaultValue: "已恢复图库偏好")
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
