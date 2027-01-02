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

        loadWindowAndAppearance(&settings, from: defaults)
        loadBehaviorAndExport(&settings, from: defaults)
        loadFilesAndThumbnails(&settings, from: defaults)
        loadLibraryAndAlbums(&settings, from: defaults)
        loadViewer(&settings, from: defaults)
        SettingsMigrationPolicy.removeDeprecatedPreferences(from: defaults)
        migrateLegacyImportLocationIfNeeded(into: &settings, defaults: defaults)

        return settings
    }

    // MARK: - Sections

    /// Window layout, appearance, sidebar selection and sort order.
    private static func loadWindowAndAppearance(
        _ settings: inout SettingsSnapshot,
        from defaults: UserDefaults
    ) {
        readNormalizedString(defaults, UserDefaultsKeys.viewModeRaw, into: &settings.viewModeRaw) {
            ViewMode(rawValue: $0)?.rawValue ?? ViewMode.grid.rawValue
        }
        readBool(defaults, UserDefaultsKeys.showSidebar, into: &settings.showSidebar)
        readBool(defaults, UserDefaultsKeys.showDetail, into: &settings.showDetail)
        readString(defaults, UserDefaultsKeys.accentColorID, into: &settings.accentColorID)
        readInt(defaults, UserDefaultsKeys.trashRetentionDays, into: &settings.trashRetentionDays)
        readInt(defaults, UserDefaultsKeys.appearanceMode, into: &settings.appearanceMode)
        readNormalizedDouble(
            defaults,
            UserDefaultsKeys.thumbnailSize,
            into: &settings.thumbnailSize,
            normalize: SettingsMigrationPolicy.normalizedThumbnailSize
        )
        readString(defaults, UserDefaultsKeys.sidebarSelection, into: &settings.sidebarSelection)
        readNormalizedString(defaults, UserDefaultsKeys.sortOption, into: &settings.sortOption) {
            SortOption(rawValue: $0)?.rawValue ?? SortOption.defaultValue.rawValue
        }
        readDouble(defaults, UserDefaultsKeys.sidebarColumnWidth, into: &settings.sidebarColumnWidth)
        readDouble(defaults, UserDefaultsKeys.filterInspectorWidth, into: &settings.filterInspectorWidth)
        readDouble(defaults, UserDefaultsKeys.detailColumnWidth, into: &settings.detailColumnWidth)
    }

    /// Behaviour toggles, export defaults, scroll anchor and settings navigation.
    private static func loadBehaviorAndExport(
        _ settings: inout SettingsSnapshot,
        from defaults: UserDefaults
    ) {
        readBool(defaults, UserDefaultsKeys.autoDeduplicate, into: &settings.autoDeduplicate)
        readBool(defaults, UserDefaultsKeys.autoGenerateThumbnails, into: &settings.autoGenerateThumbnails)
        readString(defaults, UserDefaultsKeys.defaultExportFormat, into: &settings.defaultExportFormat)
        readDouble(defaults, UserDefaultsKeys.defaultExportQuality, into: &settings.defaultExportQuality)
        readNonEmptyString(defaults, UserDefaultsKeys.scrollAnchorPhotoID, into: &settings.scrollAnchorPhotoID)
        readBool(defaults, UserDefaultsKeys.legacyMigrationFailed, into: &settings.legacyMigrationFailed)
        readString(defaults, UserDefaultsKeys.language, into: &settings.language)
        readString(defaults, UserDefaultsKeys.fontScale, into: &settings.fontScale)
        readNormalizedString(
            defaults,
            UserDefaultsKeys.lastSettingsCategory,
            into: &settings.lastSettingsCategory
        ) {
            SettingsCategory.normalized(rawValue: $0).rawValue
        }
        readBool(defaults, UserDefaultsKeys.showsAdvancedSettings, into: &settings.showsAdvancedSettings)
    }

    /// Import location, thumbnail presentation and thumbnail cache preferences.
    private static func loadFilesAndThumbnails(
        _ settings: inout SettingsSnapshot,
        from defaults: UserDefaults
    ) {
        readNonEmptyString(
            defaults,
            UserDefaultsKeys.importLocationResolvedPath,
            into: &settings.importLocationResolvedPath
        )
        readNonEmptyString(
            defaults,
            UserDefaultsKeys.defaultImportLocation,
            into: &settings.defaultImportLocation
        )
        readData(defaults, UserDefaultsKeys.importLocationBookmark, into: &settings.importLocationBookmark)
        readDouble(defaults, UserDefaultsKeys.thumbnailSpacing, into: &settings.thumbnailSpacing)
        readDouble(defaults, UserDefaultsKeys.thumbnailCornerRadius, into: &settings.thumbnailCornerRadius)
        readBool(defaults, UserDefaultsKeys.showFilename, into: &settings.showFilename)
        readBool(defaults, UserDefaultsKeys.showKindBadges, into: &settings.showKindBadges)
        readBool(defaults, UserDefaultsKeys.showImageKindBadges, into: &settings.showImageKindBadges)
        readBool(defaults, UserDefaultsKeys.asyncThumbnailCache, into: &settings.asyncThumbnailCache)
        readNormalizedInt(
            defaults,
            UserDefaultsKeys.thumbnailCacheQuality,
            into: &settings.thumbnailCacheQuality
        ) {
            ThumbnailCacheQuality(rawValue: $0)?.rawValue ?? ThumbnailCacheQuality.defaultValue.rawValue
        }
    }

    /// File-handling switches and album metadata.
    private static func loadLibraryAndAlbums(
        _ settings: inout SettingsSnapshot,
        from defaults: UserDefaults
    ) {
        readBool(defaults, UserDefaultsKeys.readEXIF, into: &settings.readEXIF)
        readNormalizedString(
            defaults,
            UserDefaultsKeys.defaultTimeSource,
            into: &settings.defaultTimeSource
        ) {
            DefaultTimeSource(rawValue: $0)?.rawValue ?? DefaultTimeSource.defaultValue.rawValue
        }
        readBool(defaults, UserDefaultsKeys.copyOnImport, into: &settings.copyOnImport)
        readBool(defaults, UserDefaultsKeys.keepOriginalPath, into: &settings.keepOriginalPath)
        readBool(defaults, UserDefaultsKeys.detectMissingFiles, into: &settings.detectMissingFiles)
        readNormalizedString(defaults, UserDefaultsKeys.albumSortMode, into: &settings.albumSortMode) {
            AlbumSortMode(rawValue: $0)?.rawValue ?? AlbumSortMode.manual.rawValue
        }
        readStringArray(defaults, UserDefaultsKeys.albumPinnedIDs, into: &settings.albumPinnedIDs)
        readStringDictionary(
            defaults,
            UserDefaultsKeys.albumCoverPhotoIDs,
            into: &settings.albumCoverPhotoIDs
        )
        settings.albumFolderStateData = defaults.data(forKey: UserDefaultsKeys.albumFolderStateData)
    }

    /// Viewer filmstrip and slideshow preferences.
    private static func loadViewer(
        _ settings: inout SettingsSnapshot,
        from defaults: UserDefaults
    ) {
        readBool(
            defaults,
            UserDefaultsKeys.viewerFilmstripVisible,
            into: &settings.viewerFilmstripVisible
        )
        readNormalizedString(
            defaults,
            UserDefaultsKeys.viewerFilmstripDensity,
            into: &settings.viewerFilmstripDensityRaw
        ) {
            FilmstripDensity(rawValue: $0)?.rawValue ?? FilmstripDensity.defaultValue.rawValue
        }
        readBool(defaults, UserDefaultsKeys.viewerStartsFocused, into: &settings.viewerStartsFocused)
        readNormalizedStoredInt(
            defaults,
            UserDefaultsKeys.slideshowInterval,
            into: &settings.slideshowIntervalRaw
        ) {
            SlideshowInterval(rawValue: $0)?.rawValue ?? SlideshowInterval.defaultValue.rawValue
        }
    }

    // MARK: - Typed readers

    /// Reads a Bool only when the key exists, so an absent key keeps the
    /// snapshot default instead of `UserDefaults.bool(forKey:)`'s `false`.
    private static func readBool(_ defaults: UserDefaults, _ key: String, into value: inout Bool) {
        guard defaults.object(forKey: key) != nil else { return }
        value = defaults.bool(forKey: key)
    }

    private static func readInt(_ defaults: UserDefaults, _ key: String, into value: inout Int) {
        guard defaults.object(forKey: key) != nil else { return }
        value = defaults.integer(forKey: key)
    }

    private static func readDouble(_ defaults: UserDefaults, _ key: String, into value: inout Double) {
        guard defaults.object(forKey: key) != nil else { return }
        value = defaults.double(forKey: key)
    }

    private static func readString(_ defaults: UserDefaults, _ key: String, into value: inout String) {
        guard let stored = defaults.string(forKey: key) else { return }
        value = stored
    }

    /// Empty strings count as absent for path and scroll-anchor preferences.
    private static func readNonEmptyString(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout String?
    ) {
        guard let stored = defaults.string(forKey: key), !stored.isEmpty else { return }
        value = stored
    }

    private static func readData(_ defaults: UserDefaults, _ key: String, into value: inout Data?) {
        guard let stored = defaults.data(forKey: key) else { return }
        value = stored
    }

    private static func readStringArray(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout [String]
    ) {
        guard let stored = defaults.stringArray(forKey: key) else { return }
        value = stored
    }

    private static func readStringDictionary(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout [String: String]
    ) {
        guard let stored = defaults.dictionary(forKey: key) as? [String: String] else { return }
        value = stored
    }

    /// Normalizes a stored enum raw value and writes the canonical form back
    /// when it differs from what was stored.
    private static func readNormalizedString(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout String,
        normalize: (String) -> String
    ) {
        guard let stored = defaults.string(forKey: key) else { return }
        let normalized = normalize(stored)
        value = normalized
        if normalized != stored {
            defaults.set(normalized, forKey: key)
        }
    }

    /// Integer preference normalized from `integer(forKey:)`; a present key of
    /// another type still yields `integer(forKey:)`'s result, as before.
    private static func readNormalizedInt(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout Int,
        normalize: (Int) -> Int
    ) {
        guard defaults.object(forKey: key) != nil else { return }
        let stored = defaults.integer(forKey: key)
        let normalized = normalize(stored)
        value = normalized
        if normalized != stored {
            defaults.set(normalized, forKey: key)
        }
    }

    /// Integer preference read strictly as `Int`; wrong-typed values are ignored.
    private static func readNormalizedStoredInt(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout Int,
        normalize: (Int) -> Int
    ) {
        guard let stored = defaults.object(forKey: key) as? Int else { return }
        let normalized = normalize(stored)
        value = normalized
        if normalized != stored {
            defaults.set(normalized, forKey: key)
        }
    }

    /// Thumbnail size is clamped, and non-finite stored values are rewritten.
    private static func readNormalizedDouble(
        _ defaults: UserDefaults,
        _ key: String,
        into value: inout Double,
        normalize: (Double) -> Double
    ) {
        guard defaults.object(forKey: key) != nil else { return }
        let stored = defaults.double(forKey: key)
        let normalized = normalize(stored)
        value = normalized
        if !stored.isFinite || normalized != stored {
            defaults.set(normalized, forKey: key)
        }
    }

    // MARK: - Legacy migration

    /// Legacy import-location migration: old string URL -> bookmark data.
    private static func migrateLegacyImportLocationIfNeeded(
        into settings: inout SettingsSnapshot,
        defaults: UserDefaults
    ) {
        guard settings.importLocationBookmark == nil,
            let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
            !legacyString.isEmpty,
            let legacyURL = URL(string: legacyString)
        else { return }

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
            Logger.app.info(
                "defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, security-scoped)"
            )
        } catch {
            // Fallback: plain bookmark (without .withSecurityScope).
            do {
                let fallbackBookmark = try legacyURL.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                settings.importLocationBookmark = fallbackBookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                settings.defaultImportLocation = nil
                Logger.app.info(
                    "defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, 普通 fallback, 跨 launch 失效但当前 session OK)"
                )
            } catch {
                // The old path is usually stale; keep the old string so ImportViewModel can clean it up and notify on the next import.
                Logger.app.warning(
                    "legacy defaultImportLocation migration \(legacyString, privacy: .private) 无法升级为 bookmark: \(String(describing: error), privacy: .private)"
                )
                // A toast cannot be shown directly during launch; pass an @Observable flag to ContentViewModel.
                settings.legacyMigrationFailed = true
            }
        }
    }
}
