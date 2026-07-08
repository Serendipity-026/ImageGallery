//
//  Copy+ImportLocation.swift
//  ImageGallery
//
//  Copy enum ImportLocation 微文案 (V6.37.10 + V6.39.0 + V6.39.1 段)
//  V6.41.3 (UI refactor): 从 Copy.swift 抽出 — 1 抽 101 行 (1-indexed 21-121)
//
//  抽走段 (3 个 MARK group):
//   - V6.37.10: 根 + 导入 + 顶层视图 (14 let+func, ImageGalleryApp 菜单项)
//   - V6.39.0: Settings Refactor — 设置页与导入位置文案
//   - V6.39.1: File menu 清空回收站 + 默认导入位置相关 (21 let+func, 跟 File menu 配对)
//
//  范式: enum Copy extension (跟 V6.41 Copy+Core / V6.41.1 Copy+UI / V6.41.2 Copy+Settings 范式一致)
//   - 跟 V6.96.33.2 MainSplitView+Navigation 抽 navTick 范式一致
//   - 0 业务逻辑改动, 0 调用方变化 (Copy.menuShare / Copy.settingGeneralXxx / Copy.emptyRecycleBinXxx 等直接访问 OK)
//
//  V6.37.10: 根 + 导入 + 顶层视图 (ImageGalleryApp 菜单项)
//  V6.39.0: Settings Refactor + 默认导入位置 (跟 SettingsView 配对)
//  V6.39.1: File menu 清空回收站 + 默认导入位置 (跟 File menu 配对)
//  V6.163: importLocationUnavailable 收 4 个散点 (复用 importLocationMissingMessage / importLocationPermissionDeniedMessage)
//

import Foundation

extension Copy {
    // MARK: - V6.37.10: 根 + 导入 + 顶层视图
    // ImageGalleryApp 菜单项 (新文件夹复用 Copy.newFolder)
    static let menuShare = String(localized: "menuShare", defaultValue: "分享…")
    static let menuStartSpeaking = String(localized: "menuStartSpeaking", defaultValue: "开始朗读")
    // V6.95.50: box select 快捷键菜单文案 (Photos / Finder 范式)
    static let menuSelectAll = String(localized: "menuSelectAll", defaultValue: "全选")
    static let menuDeselectAll = String(localized: "menuDeselectAll", defaultValue: "取消全选")
    // ImageImporter — 进度 text (4 段, 1 个无参 + 3 个插值)
    // V6.95.51 (P3 清理): 删 4 个 importProgress 翻译 key
    //   - importProgressIdle/Active/Failures: 原本给 ImportProgress.displayText 用
    //   - importPreparing: 原本给 ImportProgress.percentText 用
    //   - 2 个 display helper 删了 (0 reader), 4 个 key 跟着删
    //   - 状态条现在 inline 渲染 ProgressView + "XX%" (MainSplitView:504), 不用这几个 key

    // 通用 page — 高级 actions section
    static let settingsAdvancedTitle = String(localized: "settingsAdvancedTitle", defaultValue: "高级")
    static let settingsAdvancedSubtitle = String(localized: "settingsAdvancedSubtitle", defaultValue: "一次性操作, 不会持久化偏好。")
    static let settingsOpenDataFolderLabel = String(localized: "settingsOpenDataFolderLabel", defaultValue: "数据文件夹")
    static let settingsOpenDataFolderButton = String(localized: "settingsOpenDataFolderButton", defaultValue: "在 Finder 中显示")
    // V6.46: destructive button tooltips — .help() tooltip 详细说明 (Photos 真版模式)
    static let settingsOpenDataFolderTooltip = String(localized: "settingsOpenDataFolderTooltip", defaultValue: "在 Finder 中显示 App 数据存储目录 (Application Support/ImageGallery)")
    // V6.70: 删 settingsResetOnboardingTooltip — OnboardingView 取消
    static let settingsEmptyTrashTooltip = String(localized: "settingsEmptyTrashTooltip", defaultValue: "永久删除回收站中所有照片, 无法撤销")
    // V6.70: 删 settingsResetOnboardingLabel/Button — OnboardingView 取消
    // 缩略图大小 — min/max label
    static let settingsThumbnailSizeSmall = String(localized: "settingsThumbnailSizeSmall", defaultValue: "小")
    static let settingsThumbnailSizeLarge = String(localized: "settingsThumbnailSizeLarge", defaultValue: "大")
    // 视图模式 picker label
    static let settingsViewModeLabel = String(localized: "settingsViewModeLabel", defaultValue: "视图")
    // 通用 page — 缩略图布局搬到外观 page, 加 LayoutTitle/Subtitle
    static let settingsLayoutTitle = String(localized: "settingsLayoutTitle", defaultValue: "缩略图布局")
    static let settingsLayoutSubtitle = String(localized: "settingsLayoutSubtitle", defaultValue: "缩略图的显示形状。方格按比例裁切, 按比例保留原图比例。")
    static let settingsCategoryLibrary = String(localized: "settingsCategoryLibrary", defaultValue: "图库")
    // V6.41: Photos 风格 detail 顶部大标题下方 subtitle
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
    // V6.70: 删 Reset Onboarding confirm 3 key — OnboardingView 取消
    // static let settingsResetOnboardingConfirmTitle = String(...) // deleted
    // static let settingsResetOnboardingConfirmMessage = String(...) // deleted
    // static let settingsResetOnboardingConfirmAction = String(...) // deleted

    // MARK: - V6.39.1: File menu 清空回收站 + 默认导入位置相关
    static let menuEmptyTrash = String(localized: "menuEmptyTrash", defaultValue: "清空回收站…")
    static let menuEmptyTrashTooltip = String(localized: "menuEmptyTrashTooltip", defaultValue: "永久删除回收站中的所有照片")
    // defaultImportLocation 用过 / 未设置 时 NSOpenPanel 的 fallback title (跟原 importPanelTitle 一致)
    static let importLocationMissingTitle = String(localized: "importLocationMissingTitle", defaultValue: "默认导入位置不存在")
    static let importLocationMissingMessage = String(localized: "importLocationMissingMessage", defaultValue: "之前选择的文件夹已被移动或删除, 请重新选择。")
    // V6.P4.3 (Phase 4 import 打磨, 2026-07-07): 拖入文件但没找到任何支持图片 — toast 反馈
    //   改前: handleDrop 内 collector.urls 全是 non-image, group.notify 时 imageURLs 为空 → 静默 return
    //         用户拖入文件夹却没反应, 不知道是没找到图还是不接受
    //   改后: imageURLs.isEmpty 触发 toast "未找到可导入的图片（支持 JPG / PNG / HEIC / TIFF / GIF / BMP / WebP）"
    static let importNoImagesFound = String(localized: "importNoImagesFound", defaultValue: "未找到可导入的图片（支持 JPG / PNG / HEIC / TIFF / GIF / BMP / WebP）")
    // V6.P4.4 (Phase 4 import 打磨, 2026-07-07): 用户取消导入 — toast 反馈
    //   改前: cancelImport task.cancel() 后 importProgress 保留 (注释说"显示已取消"), 但 0 UI 反馈
    //   改后: cancel 后给 toast "导入已取消", .normal duration
    //   视觉: 跟 macOS Photos 真版 cancel import 一致
    static let importCancelled = String(localized: "importCancelled", defaultValue: "导入已取消")
    // V6.95.2 (audit C24): bookmark 解析时 TCC 拒绝授权 — 跟 missing 区分 (后者是物理失效)
    static let importLocationPermissionDeniedMessage = String(localized: "importLocationPermissionDeniedMessage", defaultValue: "无法访问默认导入位置, 请在系统设置中允许 ImageGallery 访问该文件夹。")

    // V6.163 (C21 follow-up): import location 失效原因 — 收 4 个散点 (ImportViewModel L120/154/172/180)
    //   + handleBookmarkError 4 case. 复用现有 importLocationMissingMessage / importLocationPermissionDeniedMessage
    //   .missing / .permissionDenied 直接走 existing 2 string, 不破坏 i18n key 兼容
    //   .stale (跟 .missing 等价) / .invalidData (罕见, 复用 .missing) / .unknown (复用 .missing) 走同一文案
    static func importLocationUnavailable(_ reason: ImportLocationIssue) -> String {
        switch reason {
        case .missing, .stale, .invalidData, .unknown:
            return importLocationMissingMessage
        case .permissionDenied:
            return importLocationPermissionDeniedMessage
        // V6.202: @unknown default 兜底 — 未来 ImportLocationIssue 加新 case 走 .missing 范式
        @unknown default: return importLocationMissingMessage
        }
    }
}
