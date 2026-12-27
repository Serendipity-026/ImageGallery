//
//  Settings+Reset.swift
//  ImageGallery
//
//  Restores user settings to their default values.
//
//  关联字段 (主 file + extension):
//    - defaults: UserDefaults (L37)
//    - *.defaultValue (Models/{TrashRetentionDays,AppearanceMode,AccentColor,ExportFormat,FontScale}.swift)
//    - didSet 在 reset 内会触发 → 写回 UserDefaults (与 init 行为一致, didSet 不在 init 触发)
//    - 不重置 scrollAnchorPhotoID — per-window 状态, 不应被一键抹掉
//

import Foundation
import SwiftUI

extension UserSettings {
    // MARK: - Reset

    /// 恢复全局设置；不重置 scrollAnchorPhotoID 这类 per-window 状态。
    func reset() {
        resetViewingPreferences()
        resetLibraryPreferences()

        viewModeRaw = ViewMode.grid.rawValue
        showsAdvancedSettings = false
        showSidebar = true
        showDetail = true
        accentColorID = AccentColor.system.rawValue
        trashRetentionDays = TrashRetentionDays.defaultValue.rawValue
        appearanceMode = AppearanceMode.defaultValue.rawValue
        sidebarSelection = "all"
        sortOption = SortOption.filenameAsc.rawValue
        sidebarColumnWidth = 220.0
        filterInspectorWidth = 320.0
        detailColumnWidth = 360.0
        language = Language.zhHans.rawValue
        defaultExportQuality = 0.9
        fontScale = FontScale.defaultValue.rawValue
        albumSortMode = AlbumSortMode.manual.rawValue
        albumPinnedIDs = []
        albumCoverPhotoIDs = [:]
        albumFolderStateData = nil
        // scrollAnchorPhotoID 不在 reset 范围——是 per-window 状态
    }

    /// Restores only controls exposed on the Viewing settings page.
    /// Photos, albums, library location, and import behavior are unaffected.
    func resetViewingPreferences() {
        thumbnailSize = Double(ThumbnailSizingPolicy.defaultSize)
        thumbnailSpacing = 4
        thumbnailCornerRadius = 4
        showFilename = false
        showKindBadges = true
        showImageKindBadges = false
        asyncThumbnailCache = true
        thumbnailCacheQuality = ThumbnailCacheQuality.defaultValue.rawValue
        viewerFilmstripVisible = true
        viewerFilmstripDensityRaw = FilmstripDensity.defaultValue.rawValue
        viewerStartsFocused = false
        slideshowIntervalRaw = SlideshowInterval.defaultValue.rawValue
    }

    /// Restores library and import preferences without touching the library's
    /// records, photo files, backups, or Recycle Bin contents.
    func resetLibraryPreferences() {
        defaultImportLocation = nil
        importLocationBookmark = nil
        importLocationResolvedPath = nil
        autoDeduplicate = true
        autoGenerateThumbnails = true
        readEXIF = true
        defaultTimeSource = DefaultTimeSource.defaultValue.rawValue
        copyOnImport = true
        keepOriginalPath = false
        detectMissingFiles = true
    }
}
