//
//  Settings.swift
//  ImageGallery
//
//  Observable UserDefaults-backed settings model.
//  Each stored property mirrors one key and writes changes through didSet.
//  init(defaults:) loads persisted values and supports isolated suites in tests.
//  The initializer assigns a SettingsLoader snapshot; loading, normalization
//  and legacy import-location bookmark migration live in SettingsLoader.swift.
//
//  Naming: SwiftUI already has a Settings scene (ImageGalleryApp.swift:92 uses `Settings { SettingsView() }`),
//  so this class is named UserSettings, while ContentViewModel still calls the `var settings = UserSettings()` field settings (shorter at call sites)
//
//  Note: the @Observable macro only supports classes, not structs, so UserSettings is a final class
//  (rather than an @Observable struct with value semantics — we need reference semantics so views observe changes)
//

import Foundation
import SwiftUI

/// Observable mirror of UserDefaults-backed app settings.
@MainActor
@Observable
final class UserSettings {
    /// Defaults to .standard; tests can inject an isolated suite.
    private let defaults: UserDefaults

    // MARK: - UserDefaults-backed fields

    /// Current view mode.
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }

    /// Sidebar visibility.
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }

    /// Inspector visibility.
    var showDetail: Bool = true {
        didSet { defaults.set(showDetail, forKey: UserDefaultsKeys.showDetail) }
    }

    /// Accent color.
    var accentColorID: String = AccentColor.system.rawValue {
        didSet { defaults.set(accentColorID, forKey: UserDefaultsKeys.accentColorID) }
    }

    /// Trash retention days.
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue {
        didSet { defaults.set(trashRetentionDays, forKey: UserDefaultsKeys.trashRetentionDays) }
    }

    /// Appearance mode.
    var appearanceMode: Int = AppearanceMode.defaultValue.rawValue {
        didSet { defaults.set(appearanceMode, forKey: UserDefaultsKeys.appearanceMode) }
    }

    /// Thumbnail size.
    var thumbnailSize: Double = Double(ThumbnailSizingPolicy.defaultSize) {
        didSet {
            let clamped = ThumbnailSizingPolicy.clamp(thumbnailSize)
            if clamped != thumbnailSize {
                thumbnailSize = clamped
            }
            defaults.set(clamped, forKey: UserDefaultsKeys.thumbnailSize)
        }
    }

    /// Selected sidebar item.
    var sidebarSelection: String = "all" {
        didSet { defaults.set(sidebarSelection, forKey: UserDefaultsKeys.sidebarSelection) }
    }

    /// Default sort option.
    var sortOption: String = SortOption.filenameAsc.rawValue {
        didSet { defaults.set(sortOption, forKey: UserDefaultsKeys.sortOption) }
    }

    /// Sidebar column width persistence
    var sidebarColumnWidth: Double = 220 {
        didSet { defaults.set(sidebarColumnWidth, forKey: UserDefaultsKeys.sidebarColumnWidth) }
    }

    /// User-preferred width of the filter panel; the displayed width may be temporarily smaller when the window is narrow.
    var filterInspectorWidth: Double = 320 {
        didSet { defaults.set(filterInspectorWidth, forKey: UserDefaultsKeys.filterInspectorWidth) }
    }

    /// Inspector column width.
    var detailColumnWidth: Double = 360 {
        didSet { defaults.set(detailColumnWidth, forKey: UserDefaultsKeys.detailColumnWidth) }
    }

    /// Legacy import toggle, read during migration but no longer persisted.
    var autoDeduplicate: Bool = true

    /// Legacy import toggle, read during migration but no longer persisted.
    var autoGenerateThumbnails: Bool = true

    /// Default export format.
    var defaultExportFormat: String = ExportFormat.defaultValue.rawValue {
        didSet { defaults.set(defaultExportFormat, forKey: UserDefaultsKeys.defaultExportFormat) }
    }

    /// Default export quality (0.0-1.0).
    var defaultExportQuality: Double = 0.9 {
        didSet { defaults.set(defaultExportQuality, forKey: UserDefaultsKeys.defaultExportQuality) }
    }

    /// Scroll anchor photo ID; an empty string is treated as nil.
    var scrollAnchorPhotoID: String? = nil {
        didSet { defaults.set(scrollAnchorPhotoID, forKey: UserDefaultsKeys.scrollAnchorPhotoID) }
    }

    /// legacy import-location bookmark migration failed flag.
    var legacyMigrationFailed: Bool = false {
        didSet { defaults.set(legacyMigrationFailed, forKey: UserDefaultsKeys.legacyMigrationFailed) }
    }

    /// UI language.
    var language: String = Language.zhHans.rawValue {
        didSet { defaults.set(language, forKey: UserDefaultsKeys.language) }
    }

    /// Font scale.
    var fontScale: String = FontScale.defaultValue.rawValue {
        didSet { defaults.set(fontScale, forKey: UserDefaultsKeys.fontScale) }
    }

    /// Typed FontScale computed property, kept in sync with the raw `fontScale` in both directions.
    var appFontScale: FontScale {
        get { FontScale(rawValue: fontScale) ?? .defaultValue }
        set { fontScale = newValue.rawValue }
    }

    /// Last category opened in SettingsView.
    var lastSettingsCategory: String = SettingsCategory.general.rawValue {
        didSet { defaults.set(lastSettingsCategory, forKey: UserDefaultsKeys.lastSettingsCategory) }
    }

    /// Whether troubleshooting and performance controls are shown in Settings.
    /// Kept as a preference so advanced controls do not reappear unexpectedly.
    var showsAdvancedSettings: Bool = false {
        didSet { defaults.set(showsAdvancedSettings, forKey: UserDefaultsKeys.showsAdvancedSettings) }
    }

    /// Actual path resolved from the bookmark; differs from defaultImportLocation:
    ///   - defaultImportLocation = user-set path (may be the legacy .fileURL format, resolved at startup)
    ///   - importLocationResolvedPath = real path resolved from the bookmark (UI display + comparison)
    ///   Written by ImportViewModel.startImport L60/115/123
    var importLocationResolvedPath: String? = nil {
        didSet { defaults.set(importLocationResolvedPath, forKey: UserDefaultsKeys.importLocationResolvedPath) }
    }

    /// Default import location path string; the path is shown in the UI and the bookmark grants security-scoped access.
    var defaultImportLocation: String? = nil {
        didSet { defaults.set(defaultImportLocation, forKey: UserDefaultsKeys.defaultImportLocation) }
    }

    /// Security-scoped bookmark for the default import location; paired with defaultImportLocation.
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

    /// Thumbnail spacing (pt) — range 2-16, default 4
    var thumbnailSpacing: Double = 4 {
        didSet { defaults.set(thumbnailSpacing, forKey: UserDefaultsKeys.thumbnailSpacing) }
    }

    /// Thumbnail corner radius (pt) — range 0-16, default 4
    var thumbnailCornerRadius: Double = 4 {
        didSet { defaults.set(thumbnailCornerRadius, forKey: UserDefaultsKeys.thumbnailCornerRadius) }
    }

    /// Whether to show file names (label at the bottom of each cell)
    var showFilename: Bool = false {
        didSet { defaults.set(showFilename, forKey: UserDefaultsKeys.showFilename) }
    }

    /// Whether to show the media kind badge at the top-right corner of a thumbnail (image/video/audio/document/web page)
    var showKindBadges: Bool = true {
        didSet { defaults.set(showKindBadges, forKey: UserDefaultsKeys.showKindBadges) }
    }

    /// Whether images also show the "Image" badge. Off by default: images are already self-evident,
    /// and tagging a screenful of photos with the same label only adds noise.
    var showImageKindBadges: Bool = false {
        didSet { defaults.set(showImageKindBadges, forKey: UserDefaultsKeys.showImageKindBadges) }
    }

    /// Legacy preference retained only so existing UserDefaults values remain
    /// readable. Thumbnail decoding is always asynchronous to protect scroll
    /// performance, and the setting is no longer exposed in Settings. Init
    /// must not write deprecated keys back after migration removes them.
    var asyncThumbnailCache: Bool = true

    /// Thumbnail cache quality — 3 levels: low/medium/high
    var thumbnailCacheQuality: Int = ThumbnailCacheQuality.defaultValue.rawValue {
        didSet { defaults.set(thumbnailCacheQuality, forKey: UserDefaultsKeys.thumbnailCacheQuality) }
    }

    /// Whether to read EXIF on import — controls whether defaultTimeSource takes effect
    var readEXIF: Bool = true

    /// Default time source on import — 3 options: exif/createdAt/importedAt
    var defaultTimeSource: String = DefaultTimeSource.defaultValue.rawValue

    /// Copy originals on import; when false, only the original path is referenced in the database.
    var copyOnImport: Bool = true

    /// Keep the original file path.
    var keepOriginalPath: Bool = false

    /// Detect missing files.
    var detectMissingFiles: Bool = true

    /// Album-list presentation belongs to the current library experience, but
    /// does not change albums or photos themselves.
    var albumSortMode: String = AlbumSortMode.manual.rawValue {
        didSet { defaults.set(albumSortMode, forKey: UserDefaultsKeys.albumSortMode) }
    }

    /// UUID strings keep this preference property-list compatible.
    var albumPinnedIDs: [String] = [] {
        didSet { defaults.set(albumPinnedIDs, forKey: UserDefaultsKeys.albumPinnedIDs) }
    }

    /// Album UUID -> selected cover-photo UUID. Invalid/orphan entries are
    /// ignored at render time and are safe to retain until the next update.
    var albumCoverPhotoIDs: [String: String] = [:] {
        didSet { defaults.set(albumCoverPhotoIDs, forKey: UserDefaultsKeys.albumCoverPhotoIDs) }
    }

    /// JSON-encoded `AlbumFolderState`. Album folders are presentation-only,
    /// so storing their small structure alongside covers and pinning keeps
    /// existing SwiftData albums fully backward compatible.
    var albumFolderStateData: Data? = nil {
        didSet { defaults.set(albumFolderStateData, forKey: UserDefaultsKeys.albumFolderStateData) }
    }

    /// Whether the viewer opens with its contextual filmstrip visible.
    var viewerFilmstripVisible: Bool = true {
        didSet { defaults.set(viewerFilmstripVisible, forKey: UserDefaultsKeys.viewerFilmstripVisible) }
    }

    /// Raw storage for the viewer filmstrip density. Use
    /// `viewerFilmstripDensity` for a normalized typed value.
    var viewerFilmstripDensityRaw: String = FilmstripDensity.defaultValue.rawValue {
        didSet { defaults.set(viewerFilmstripDensityRaw, forKey: UserDefaultsKeys.viewerFilmstripDensity) }
    }

    /// Opens Viewer in a content-first layout. The native sidebar control is
    /// still available for each Viewer session, and the Library sidebar is
    /// deliberately unaffected.
    var viewerStartsFocused: Bool = false {
        didSet { defaults.set(viewerStartsFocused, forKey: UserDefaultsKeys.viewerStartsFocused) }
    }

    /// Raw storage for the slideshow advance interval. Use
    /// `slideshowInterval` for a normalized typed value.
    var slideshowIntervalRaw: Int = SlideshowInterval.defaultValue.rawValue {
        didSet { defaults.set(slideshowIntervalRaw, forKey: UserDefaultsKeys.slideshowInterval) }
    }

    // MARK: - Init

    /// Loads persisted values when present; missing or invalid values keep field defaults.
    /// See SettingsLoader for the normalization and legacy import-location migration.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let loaded = SettingsLoader.load(from: defaults)

        viewModeRaw = loaded.viewModeRaw
        showSidebar = loaded.showSidebar
        showDetail = loaded.showDetail
        accentColorID = loaded.accentColorID
        trashRetentionDays = loaded.trashRetentionDays
        appearanceMode = loaded.appearanceMode
        thumbnailSize = loaded.thumbnailSize
        sidebarSelection = loaded.sidebarSelection
        sortOption = loaded.sortOption
        sidebarColumnWidth = loaded.sidebarColumnWidth
        filterInspectorWidth = loaded.filterInspectorWidth
        detailColumnWidth = loaded.detailColumnWidth
        autoDeduplicate = loaded.autoDeduplicate
        autoGenerateThumbnails = loaded.autoGenerateThumbnails
        defaultExportFormat = loaded.defaultExportFormat
        defaultExportQuality = loaded.defaultExportQuality
        scrollAnchorPhotoID = loaded.scrollAnchorPhotoID
        legacyMigrationFailed = loaded.legacyMigrationFailed
        language = loaded.language
        fontScale = loaded.fontScale
        lastSettingsCategory = loaded.lastSettingsCategory
        showsAdvancedSettings = loaded.showsAdvancedSettings
        importLocationResolvedPath = loaded.importLocationResolvedPath
        defaultImportLocation = loaded.defaultImportLocation
        importLocationBookmark = loaded.importLocationBookmark
        thumbnailSpacing = loaded.thumbnailSpacing
        thumbnailCornerRadius = loaded.thumbnailCornerRadius
        showFilename = loaded.showFilename
        showKindBadges = loaded.showKindBadges
        showImageKindBadges = loaded.showImageKindBadges
        asyncThumbnailCache = loaded.asyncThumbnailCache
        thumbnailCacheQuality = loaded.thumbnailCacheQuality
        readEXIF = loaded.readEXIF
        defaultTimeSource = loaded.defaultTimeSource
        copyOnImport = loaded.copyOnImport
        keepOriginalPath = loaded.keepOriginalPath
        detectMissingFiles = loaded.detectMissingFiles
        albumSortMode = loaded.albumSortMode
        albumPinnedIDs = loaded.albumPinnedIDs
        albumCoverPhotoIDs = loaded.albumCoverPhotoIDs
        albumFolderStateData = loaded.albumFolderStateData
        viewerFilmstripVisible = loaded.viewerFilmstripVisible
        viewerFilmstripDensityRaw = loaded.viewerFilmstripDensityRaw
        viewerStartsFocused = loaded.viewerStartsFocused
        slideshowIntervalRaw = loaded.slideshowIntervalRaw
    }
}
