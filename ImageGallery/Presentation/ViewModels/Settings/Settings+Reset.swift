//
//  Settings+Reset.swift
//  ImageGallery
//
//  Restores user settings to their default values.
//
//  Related fields (main file + extension):
//    - defaults: UserDefaults (L37)
//    - *.defaultValue (Models/{TrashRetentionDays,AppearanceMode,AccentColor,ExportFormat,FontScale}.swift)
//    - didSet fires inside reset and writes back to UserDefaults (same as init behavior; didSet does not fire in init)
//    - Does not reset scrollAnchorPhotoID — per-window state that must not be wiped by a one-click reset
//

import Foundation
import SwiftUI

extension UserSettings {
    // MARK: - Reset

    /// Restores global settings; leaves per-window state such as scrollAnchorPhotoID untouched.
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
        // scrollAnchorPhotoID is out of scope for reset — it is per-window state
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
