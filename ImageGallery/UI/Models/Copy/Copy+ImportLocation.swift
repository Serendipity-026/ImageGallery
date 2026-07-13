//
//  Copy+ImportLocation.swift
//  ImageGallery
//
//  Import location, advanced settings, and trash menu copy.
//

import Foundation

extension Copy {
    // MARK: - 根 + 导入 + 顶层视图
    // ImageGalleryApp 菜单项 (新文件夹复用 Copy.newFolder)
    static let menuShare = String(localized: "menuShare", defaultValue: "分享…")
    static let menuStartSpeaking = String(localized: "menuStartSpeaking", defaultValue: "开始朗读")
    static let menuSelectAll = String(localized: "menuSelectAll", defaultValue: "全选")
    static let menuDeselectAll = String(localized: "menuDeselectAll", defaultValue: "取消全选")

    // 通用 page — 高级 actions section
    static let settingsAdvancedTitle = String(localized: "settingsAdvancedTitle", defaultValue: "高级")
    static let settingsAdvancedSubtitle = String(localized: "settingsAdvancedSubtitle", defaultValue: "一次性操作, 不会持久化偏好。")
    static let settingsOpenDataFolderLabel = String(localized: "settingsOpenDataFolderLabel", defaultValue: "数据文件夹")
    static let settingsOpenDataFolderButton = String(localized: "settingsOpenDataFolderButton", defaultValue: "在 Finder 中显示")
    static let settingsOpenDataFolderTooltip = String(localized: "settingsOpenDataFolderTooltip", defaultValue: "在 Finder 中显示 App 数据存储目录 (Application Support/ImageGallery)")
    static let settingsEmptyTrashTooltip = String(localized: "settingsEmptyTrashTooltip", defaultValue: "永久删除回收站中所有照片, 无法撤销")
    // 缩略图大小 — min/max label
    static let settingsThumbnailSizeSmall = String(localized: "settingsThumbnailSizeSmall", defaultValue: "小")
    static let settingsThumbnailSizeLarge = String(localized: "settingsThumbnailSizeLarge", defaultValue: "大")
    // 视图模式 picker label
    static let settingsViewModeLabel = String(localized: "settingsViewModeLabel", defaultValue: "视图")
    // 通用 page — 缩略图布局搬到外观 page, 加 LayoutTitle/Subtitle
    static let settingsLayoutTitle = String(localized: "settingsLayoutTitle", defaultValue: "缩略图布局")
    static let settingsLayoutSubtitle = String(localized: "settingsLayoutSubtitle", defaultValue: "缩略图的显示形状。方格按比例裁切, 按比例保留原图比例。")
    static let settingsCategoryLibrary = String(localized: "settingsCategoryLibrary", defaultValue: "图库")
    static let settingsCategoryGeneralSubtitle = String(localized: "settingsCategoryGeneralSubtitle", defaultValue: "启动默认值与高级操作")
    static let settingsCategoryLibrarySubtitle = String(localized: "settingsCategoryLibrarySubtitle", defaultValue: "导入与导出的默认行为")
    // Library page — 默认导入位置 (NSOpenPanel)
    static let settingsImportLocationTitle = String(localized: "settingsImportLocationTitle", defaultValue: "默认导入位置")
    static let settingsImportLocationSubtitle = String(localized: "settingsImportLocationSubtitle", defaultValue: "设置后, ⌘O 自动打开这个文件夹。留空则每次手动选择。")
    static let settingsImportLocationLabel = String(localized: "settingsImportLocationLabel", defaultValue: "文件夹")
    static let settingsImportLocationChooseButton = String(localized: "settingsImportLocationChooseButton", defaultValue: "选择...")
    static let settingsImportLocationClearButton = String(localized: "settingsImportLocationClearButton", defaultValue: "清除")
    static let settingsImportLocationEmpty = String(localized: "settingsImportLocationEmpty", defaultValue: "未设置")
    // Trash page — 清空回收站
    static let settingsEmptyTrashTitle = String(localized: "settingsEmptyTrashTitle", defaultValue: "清空回收站")
    static let settingsEmptyTrashSubtitle = String(localized: "settingsEmptyTrashSubtitle", defaultValue: "永久删除所有回收站中的照片, 无法撤销。")
    static let settingsEmptyTrashLabel = String(localized: "settingsEmptyTrashLabel", defaultValue: "所有已删除照片")
    static let settingsEmptyTrashButton = String(localized: "settingsEmptyTrashButton", defaultValue: "立即清空")
    static let settingsEmptyTrashConfirmTitle = String(localized: "settingsEmptyTrashConfirmTitle", defaultValue: "清空回收站?")
    static let settingsEmptyTrashConfirmMessage = String(localized: "settingsEmptyTrashConfirmMessage", defaultValue: "此操作会永久删除回收站中的所有照片, 无法撤销。")
    static let settingsEmptyTrashConfirmAction = String(localized: "settingsEmptyTrashConfirmAction", defaultValue: "永久删除")
    // Retention picker (从 LibrarySettingsView 搬到 TrashSettingsView)
    static let settingsRetentionTitle = String(localized: "settingsRetentionTitle", defaultValue: "保留时长")
    static let settingsRetentionSubtitle = String(localized: "settingsRetentionSubtitle", defaultValue: "删除的照片在回收站中保留的天数。超过后自动永久删除。")
    // Shortcuts page
    static let settingsShortcutsTitle = String(localized: "settingsShortcutsTitle", defaultValue: "快捷键")
    static let settingsShortcutsSubtitle = String(localized: "settingsShortcutsSubtitle", defaultValue: "查看 app 内所有快捷键。也可以按 ⌘? 随时打开速查。")
    static let settingsShortcutsLabel = String(localized: "settingsShortcutsLabel", defaultValue: "完整快捷键列表")
    static let settingsShortcutsShowButton = String(localized: "settingsShortcutsShowButton", defaultValue: "打开速查")
    // MARK: - File menu 清空回收站 + 默认导入位置相关
    static let menuEmptyTrash = String(localized: "menuEmptyTrash", defaultValue: "清空回收站…")
    static let menuEmptyTrashTooltip = String(localized: "menuEmptyTrashTooltip", defaultValue: "永久删除回收站中的所有照片")
    // defaultImportLocation 用过 / 未设置 时 NSOpenPanel 的 fallback title (跟原 importPanelTitle 一致)
    static let importLocationMissingTitle = String(localized: "importLocationMissingTitle", defaultValue: "默认导入位置不存在")
    static let importLocationMissingMessage = String(localized: "importLocationMissingMessage", defaultValue: "之前选择的文件夹已被移动或删除, 请重新选择。")
    static let importNoImagesFound = String(localized: "importNoImagesFound", defaultValue: "未找到可导入的图片（支持 JPG / PNG / HEIC / TIFF / GIF / BMP / WebP）")
    static let importCancelled = String(localized: "importCancelled", defaultValue: "导入已取消")
    static let importLocationPermissionDeniedMessage = String(localized: "importLocationPermissionDeniedMessage", defaultValue: "无法访问默认导入位置, 请在系统设置中允许 ImageGallery 访问该文件夹。")

    static func importLocationUnavailable(_ reason: ImportLocationIssue) -> String {
        switch reason {
        case .missing, .stale, .invalidData, .unknown:
            return importLocationMissingMessage
        case .permissionDenied:
            return importLocationPermissionDeniedMessage
        @unknown default: return importLocationMissingMessage
        }
    }
}
