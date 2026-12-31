//
//  SettingsLoader.swift
//  ImageGallery
//
//  Reads persisted preferences from UserDefaults into a value snapshot and
//  performs the one-way normalizations / legacy migration that used to sit
//  inline in UserSettings.init. Values are handed back so the initializer only
//  assigns stored properties — assignment inside init must not fire didSet,
//  otherwise every launch would write all keys straight back.
//

import Foundation
import os

/// Complete set of persisted preferences, normalized as UserSettings exposes them.
struct SettingsSnapshot {
    var viewModeRaw: String = ViewMode.grid.rawValue
    var showSidebar: Bool = true
    var showDetail: Bool = true
    var accentColorID: String = AccentColor.system.rawValue
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue
    var appearanceMode: Int = AppearanceMode.defaultValue.rawValue
    var thumbnailSize: Double = Double(ThumbnailSizingPolicy.defaultSize)
    var sidebarSelection: String = "all"
    var sortOption: String = SortOption.filenameAsc.rawValue
    var sidebarColumnWidth: Double = 220
    var filterInspectorWidth: Double = 320
    var detailColumnWidth: Double = 360
    var autoDeduplicate: Bool = true
    var autoGenerateThumbnails: Bool = true
    var defaultExportFormat: String = ExportFormat.defaultValue.rawValue
    var defaultExportQuality: Double = 0.9
    var scrollAnchorPhotoID: String?
    var legacyMigrationFailed: Bool = false
    var language: String = Language.zhHans.rawValue
    var fontScale: String = FontScale.defaultValue.rawValue
    var lastSettingsCategory: String = SettingsCategory.general.rawValue
    var showsAdvancedSettings: Bool = false
    var importLocationResolvedPath: String?
    var defaultImportLocation: String?
    var importLocationBookmark: Data?
    var thumbnailSpacing: Double = 4
    var thumbnailCornerRadius: Double = 4
    var showFilename: Bool = false
    var showKindBadges: Bool = true
    var showImageKindBadges: Bool = false
    var asyncThumbnailCache: Bool = true
    var thumbnailCacheQuality: Int = ThumbnailCacheQuality.defaultValue.rawValue
    var readEXIF: Bool = true
    var defaultTimeSource: String = DefaultTimeSource.defaultValue.rawValue
    var copyOnImport: Bool = true
    var keepOriginalPath: Bool = false
    var detectMissingFiles: Bool = true
    var albumSortMode: String = AlbumSortMode.manual.rawValue
    var albumPinnedIDs: [String] = []
    var albumCoverPhotoIDs: [String: String] = [:]
    var albumFolderStateData: Data?
    var viewerFilmstripVisible: Bool = true
    var viewerFilmstripDensityRaw: String = FilmstripDensity.defaultValue.rawValue
    var viewerStartsFocused: Bool = false
    var slideshowIntervalRaw: Int = SlideshowInterval.defaultValue.rawValue
}

enum SettingsLoader {
    /// Loads persisted values when present; missing or invalid values keep the
    /// snapshot defaults. Normalized values that differ from what was stored
    /// are written back so the next launch reads the canonical form.
    static func load(from defaults: UserDefaults) -> SettingsSnapshot {
        var settings = SettingsSnapshot()

        if let stored = defaults.string(forKey: UserDefaultsKeys.viewModeRaw) {
            let normalized = ViewMode(rawValue: stored)?.rawValue ?? ViewMode.grid.rawValue
            settings.viewModeRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.viewModeRaw)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.showSidebar) != nil {
            settings.showSidebar = defaults.bool(forKey: UserDefaultsKeys.showSidebar)
        }
        if defaults.object(forKey: UserDefaultsKeys.showDetail) != nil {
            settings.showDetail = defaults.bool(forKey: UserDefaultsKeys.showDetail)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.accentColorID) {
            settings.accentColorID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.trashRetentionDays) != nil {
            settings.trashRetentionDays = defaults.integer(forKey: UserDefaultsKeys.trashRetentionDays)
        }
        if defaults.object(forKey: UserDefaultsKeys.appearanceMode) != nil {
            settings.appearanceMode = defaults.integer(forKey: UserDefaultsKeys.appearanceMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSize) != nil {
            let stored = defaults.double(forKey: UserDefaultsKeys.thumbnailSize)
            let normalized = SettingsMigrationPolicy.normalizedThumbnailSize(stored)
            settings.thumbnailSize = normalized
            if !stored.isFinite || normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailSize)
            }
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sidebarSelection) {
            settings.sidebarSelection = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sortOption) {
            let normalized = SortOption(rawValue: stored)?.rawValue ?? SortOption.defaultValue.rawValue
            settings.sortOption = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.sortOption)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.sidebarColumnWidth) != nil {
            settings.sidebarColumnWidth = defaults.double(forKey: UserDefaultsKeys.sidebarColumnWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.filterInspectorWidth) != nil {
            settings.filterInspectorWidth = defaults.double(forKey: UserDefaultsKeys.filterInspectorWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.detailColumnWidth) != nil {
            settings.detailColumnWidth = defaults.double(forKey: UserDefaultsKeys.detailColumnWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoDeduplicate) != nil {
            settings.autoDeduplicate = defaults.bool(forKey: UserDefaultsKeys.autoDeduplicate)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoGenerateThumbnails) != nil {
            settings.autoGenerateThumbnails = defaults.bool(forKey: UserDefaultsKeys.autoGenerateThumbnails)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultExportFormat) {
            settings.defaultExportFormat = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.defaultExportQuality) != nil {
            settings.defaultExportQuality = defaults.double(forKey: UserDefaultsKeys.defaultExportQuality)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.scrollAnchorPhotoID), !stored.isEmpty {
            settings.scrollAnchorPhotoID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.legacyMigrationFailed) != nil {
            settings.legacyMigrationFailed = defaults.bool(forKey: UserDefaultsKeys.legacyMigrationFailed)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.language) {
            settings.language = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.fontScale) {
            settings.fontScale = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.lastSettingsCategory) {
            let normalized = SettingsCategory.normalized(rawValue: stored).rawValue
            settings.lastSettingsCategory = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.lastSettingsCategory)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.showsAdvancedSettings) != nil {
            settings.showsAdvancedSettings = defaults.bool(forKey: UserDefaultsKeys.showsAdvancedSettings)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.importLocationResolvedPath), !stored.isEmpty {
            settings.importLocationResolvedPath = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultImportLocation), !stored.isEmpty {
            settings.defaultImportLocation = stored
        }
        if let stored = defaults.data(forKey: UserDefaultsKeys.importLocationBookmark) {
            settings.importLocationBookmark = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSpacing) != nil {
            settings.thumbnailSpacing = defaults.double(forKey: UserDefaultsKeys.thumbnailSpacing)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCornerRadius) != nil {
            settings.thumbnailCornerRadius = defaults.double(forKey: UserDefaultsKeys.thumbnailCornerRadius)
        }
        if defaults.object(forKey: UserDefaultsKeys.showFilename) != nil {
            settings.showFilename = defaults.bool(forKey: UserDefaultsKeys.showFilename)
        }
        if defaults.object(forKey: UserDefaultsKeys.showKindBadges) != nil {
            settings.showKindBadges = defaults.bool(forKey: UserDefaultsKeys.showKindBadges)
        }
        if defaults.object(forKey: UserDefaultsKeys.showImageKindBadges) != nil {
            settings.showImageKindBadges = defaults.bool(forKey: UserDefaultsKeys.showImageKindBadges)
        }
        if defaults.object(forKey: UserDefaultsKeys.asyncThumbnailCache) != nil {
            settings.asyncThumbnailCache = defaults.bool(forKey: UserDefaultsKeys.asyncThumbnailCache)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCacheQuality) != nil {
            let stored = defaults.integer(forKey: UserDefaultsKeys.thumbnailCacheQuality)
            let normalized = ThumbnailCacheQuality(rawValue: stored)?.rawValue ?? ThumbnailCacheQuality.defaultValue.rawValue
            settings.thumbnailCacheQuality = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailCacheQuality)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.readEXIF) != nil {
            settings.readEXIF = defaults.bool(forKey: UserDefaultsKeys.readEXIF)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultTimeSource) {
            let normalized = DefaultTimeSource(rawValue: stored)?.rawValue ?? DefaultTimeSource.defaultValue.rawValue
            settings.defaultTimeSource = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.defaultTimeSource)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.copyOnImport) != nil {
            settings.copyOnImport = defaults.bool(forKey: UserDefaultsKeys.copyOnImport)
        }
        if defaults.object(forKey: UserDefaultsKeys.keepOriginalPath) != nil {
            settings.keepOriginalPath = defaults.bool(forKey: UserDefaultsKeys.keepOriginalPath)
        }
        if defaults.object(forKey: UserDefaultsKeys.detectMissingFiles) != nil {
            settings.detectMissingFiles = defaults.bool(forKey: UserDefaultsKeys.detectMissingFiles)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.albumSortMode) {
            let normalized = AlbumSortMode(rawValue: stored)?.rawValue ?? AlbumSortMode.manual.rawValue
            settings.albumSortMode = normalized
            if normalized != stored { defaults.set(normalized, forKey: UserDefaultsKeys.albumSortMode) }
        }
        if let stored = defaults.stringArray(forKey: UserDefaultsKeys.albumPinnedIDs) {
            settings.albumPinnedIDs = stored
        }
        if let stored = defaults.dictionary(forKey: UserDefaultsKeys.albumCoverPhotoIDs) as? [String: String] {
            settings.albumCoverPhotoIDs = stored
        }
        settings.albumFolderStateData = defaults.data(forKey: UserDefaultsKeys.albumFolderStateData)

        if defaults.object(forKey: UserDefaultsKeys.viewerFilmstripVisible) != nil {
            settings.viewerFilmstripVisible = defaults.bool(forKey: UserDefaultsKeys.viewerFilmstripVisible)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.viewerFilmstripDensity) {
            let normalized = FilmstripDensity(rawValue: stored)?.rawValue ?? FilmstripDensity.defaultValue.rawValue
            settings.viewerFilmstripDensityRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.viewerFilmstripDensity)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.viewerStartsFocused) != nil {
            settings.viewerStartsFocused = defaults.bool(forKey: UserDefaultsKeys.viewerStartsFocused)
        }
        if let stored = defaults.object(forKey: UserDefaultsKeys.slideshowInterval) as? Int {
            let normalized = SlideshowInterval(rawValue: stored)?.rawValue ?? SlideshowInterval.defaultValue.rawValue
            settings.slideshowIntervalRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.slideshowInterval)
            }
        }

        SettingsMigrationPolicy.removeDeprecatedPreferences(from: defaults)
        migrateLegacyImportLocationIfNeeded(into: &settings, defaults: defaults)

        return settings
    }

    /// Legacy import-location migration: old string URL -> bookmark data.
    private static func migrateLegacyImportLocationIfNeeded(
        into settings: inout SettingsSnapshot,
        defaults: UserDefaults
    ) {
        guard settings.importLocationBookmark == nil,
              let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
              !legacyString.isEmpty,
              let legacyURL = URL(string: legacyString) else { return }

        // Prefer security-scoped bookmark, then fall back to a regular bookmark for tests.
        do {
            let bookmark = try legacyURL.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            settings.importLocationBookmark = bookmark
            defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
            settings.defaultImportLocation = nil
            Logger.app.info("defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, security-scoped)")
        } catch {
            // Fallback: 普通 bookmark (无 .withSecurityScope)。
            do {
                let fallbackBookmark = try legacyURL.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                settings.importLocationBookmark = fallbackBookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                settings.defaultImportLocation = nil
                Logger.app.info("defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, 普通 fallback, 跨 launch 失效但当前 session OK)")
            } catch {
                // 旧路径通常已失效；保留旧 string，让 ImportViewModel 下次导入时清理并提示。
                Logger.app.warning("legacy defaultImportLocation migration \(legacyString, privacy: .private) 无法升级为 bookmark: \(String(describing: error), privacy: .private)")
                // 启动期无法直接弹 toast，用 @Observable 标志位交给 ContentViewModel。
                settings.legacyMigrationFailed = true
            }
        }
    }
}
