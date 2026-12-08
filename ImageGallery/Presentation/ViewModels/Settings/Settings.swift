//
//  Settings.swift
//  ImageGallery
//
//  Observable UserDefaults-backed settings model.
//  Each stored property mirrors one key and writes changes through didSet.
//  init(defaults:) loads persisted values and supports isolated suites in tests.
//  The initializer also handles legacy import-location bookmark migration.
//
//  命名: SwiftUI 自带 Settings scene (ImageGalleryApp.swift:92 用作 `Settings { SettingsView() }`),
//  所以本类改名 UserSettings, 但 ContentViewModel 里 `var settings = UserSettings()` 字段仍叫 settings (调用点短)
//
//  注意: @Observable macro 只支持 class 不支持 struct, 所以 UserSettings 是 final class
//  (而不是 @Observable struct 拷贝值语义——我们需要引用语义让 view 订阅变化)
//

import Foundation
import SwiftUI
import os

/// Observable mirror of UserDefaults-backed app settings.
@MainActor
@Observable
final class UserSettings {
    /// 默认 .standard；测试可注入 isolated suite。
    private let defaults: UserDefaults

    // MARK: - UserDefaults-backed fields

    /// 当前视图模式。
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }

    /// 侧栏可见性。
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }

    /// 详情面板可见性。
    var showDetail: Bool = true {
        didSet { defaults.set(showDetail, forKey: UserDefaultsKeys.showDetail) }
    }

    /// 强调色。
    var accentColorID: String = AccentColor.system.rawValue {
        didSet { defaults.set(accentColorID, forKey: UserDefaultsKeys.accentColorID) }
    }

    /// 回收站保留天数。
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue {
        didSet { defaults.set(trashRetentionDays, forKey: UserDefaultsKeys.trashRetentionDays) }
    }

    /// 外观模式。
    var appearanceMode: Int = AppearanceMode.defaultValue.rawValue {
        didSet { defaults.set(appearanceMode, forKey: UserDefaultsKeys.appearanceMode) }
    }

    /// 缩略图尺寸。
    var thumbnailSize: Double = Double(ThumbnailSizingPolicy.defaultSize) {
        didSet {
            let clamped = ThumbnailSizingPolicy.clamp(thumbnailSize)
            if clamped != thumbnailSize {
                thumbnailSize = clamped
            }
            defaults.set(clamped, forKey: UserDefaultsKeys.thumbnailSize)
        }
    }

    /// 侧栏选中项。
    var sidebarSelection: String = "all" {
        didSet { defaults.set(sidebarSelection, forKey: UserDefaultsKeys.sidebarSelection) }
    }

    /// 默认排序选项。
    var sortOption: String = SortOption.filenameAsc.rawValue {
        didSet { defaults.set(sortOption, forKey: UserDefaultsKeys.sortOption) }
    }

    /// 侧栏列宽持久化
    var sidebarColumnWidth: Double = 220 {
        didSet { defaults.set(sidebarColumnWidth, forKey: UserDefaultsKeys.sidebarColumnWidth) }
    }

    /// 筛选面板的用户首选宽度；窗口过窄时显示宽度可暂时小于该值。
    var filterInspectorWidth: Double = 320 {
        didSet { defaults.set(filterInspectorWidth, forKey: UserDefaultsKeys.filterInspectorWidth) }
    }

    /// 详情面板列宽。
    var detailColumnWidth: Double = 360 {
        didSet { defaults.set(detailColumnWidth, forKey: UserDefaultsKeys.detailColumnWidth) }
    }

    /// 导入时自动去重。
    var autoDeduplicate: Bool = true {
        didSet { defaults.set(autoDeduplicate, forKey: UserDefaultsKeys.autoDeduplicate) }
    }

    /// 导入时生成缩略图。
    var autoGenerateThumbnails: Bool = true {
        didSet { defaults.set(autoGenerateThumbnails, forKey: UserDefaultsKeys.autoGenerateThumbnails) }
    }

    /// 默认导出格式。
    var defaultExportFormat: String = ExportFormat.defaultValue.rawValue {
        didSet { defaults.set(defaultExportFormat, forKey: UserDefaultsKeys.defaultExportFormat) }
    }

    /// 默认导出质量 (0.0-1.0)。
    var defaultExportQuality: Double = 0.9 {
        didSet { defaults.set(defaultExportQuality, forKey: UserDefaultsKeys.defaultExportQuality) }
    }

    /// 滚动锚点 photo ID；空字符串按 nil 处理。
    var scrollAnchorPhotoID: String? = nil {
        didSet { defaults.set(scrollAnchorPhotoID, forKey: UserDefaultsKeys.scrollAnchorPhotoID) }
    }

    /// legacy import-location bookmark migration failed flag.
    var legacyMigrationFailed: Bool = false {
        didSet { defaults.set(legacyMigrationFailed, forKey: UserDefaultsKeys.legacyMigrationFailed) }
    }

    /// UI 语言。
    var language: String = Language.zhHans.rawValue {
        didSet { defaults.set(language, forKey: UserDefaultsKeys.language) }
    }

    /// 字号缩放。
    var fontScale: String = FontScale.defaultValue.rawValue {
        didSet { defaults.set(fontScale, forKey: UserDefaultsKeys.fontScale) }
    }

    /// typed FontScale 计算属性，跟 raw `fontScale` 双向同步。
    var appFontScale: FontScale {
        get { FontScale(rawValue: fontScale) ?? .defaultValue }
        set { fontScale = newValue.rawValue }
    }

    /// SettingsView 上次打开的分类。
    var lastSettingsCategory: String = SettingsCategory.general.rawValue {
        didSet { defaults.set(lastSettingsCategory, forKey: UserDefaultsKeys.lastSettingsCategory) }
    }

    /// Whether troubleshooting and performance controls are shown in Settings.
    /// Kept as a preference so advanced controls do not reappear unexpectedly.
    var showsAdvancedSettings: Bool = false {
        didSet { defaults.set(showsAdvancedSettings, forKey: UserDefaultsKeys.showsAdvancedSettings) }
    }

    /// bookmark 解析出来的实际路径；跟 defaultImportLocation 区别:
    ///   - defaultImportLocation = 用户设置的路径 (可能 .fileURL 旧格式, 启动时 resolve)
    ///   - importLocationResolvedPath = bookmark resolve 出的真实路径 (UI 显示 + 比较)
    ///   ImportViewModel.startImport L60/115/123 写入
    var importLocationResolvedPath: String? = nil {
        didSet { defaults.set(importLocationResolvedPath, forKey: UserDefaultsKeys.importLocationResolvedPath) }
    }

    /// 默认导入位置路径字符串；路径给 UI 显示，bookmark 给 security-scoped 访问。
    var defaultImportLocation: String? = nil {
        didSet { defaults.set(defaultImportLocation, forKey: UserDefaultsKeys.defaultImportLocation) }
    }

    /// 默认导入位置 security-scoped bookmark；跟 defaultImportLocation 配对使用。
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

    /// 缩略图间距 (pt) — 范围 2-16, 默认 4
    var thumbnailSpacing: Double = 4 {
        didSet { defaults.set(thumbnailSpacing, forKey: UserDefaultsKeys.thumbnailSpacing) }
    }

    /// 缩略图圆角 (pt) — 范围 0-16, 默认 4
    var thumbnailCornerRadius: Double = 4 {
        didSet { defaults.set(thumbnailCornerRadius, forKey: UserDefaultsKeys.thumbnailCornerRadius) }
    }

    /// 是否显示文件名 (cell 底部 label)
    var showFilename: Bool = false {
        didSet { defaults.set(showFilename, forKey: UserDefaultsKeys.showFilename) }
    }

    /// 是否在缩略图右上角显示素材类型（图片/视频/音频/文档/网页）
    var showKindBadges: Bool = true {
        didSet { defaults.set(showKindBadges, forKey: UserDefaultsKeys.showKindBadges) }
    }

    /// 图片是否也显示「图片」角标。默认关闭：图片本身已足够明确，
    /// 一屏十几张照片全挂上同一个标签只会增加噪音。
    var showImageKindBadges: Bool = false {
        didSet { defaults.set(showImageKindBadges, forKey: UserDefaultsKeys.showImageKindBadges) }
    }

    /// Legacy preference retained only so existing UserDefaults values remain
    /// readable. Thumbnail decoding is always asynchronous to protect scroll
    /// performance, and the setting is no longer exposed in Settings.
    var asyncThumbnailCache: Bool = true {
        didSet { defaults.set(asyncThumbnailCache, forKey: UserDefaultsKeys.asyncThumbnailCache) }
    }

    /// 缩略图缓存质量 — 3 档 low/medium/high
    var thumbnailCacheQuality: Int = ThumbnailCacheQuality.defaultValue.rawValue {
        didSet { defaults.set(thumbnailCacheQuality, forKey: UserDefaultsKeys.thumbnailCacheQuality) }
    }

    /// 导入时是否读取 EXIF — 决定 defaultTimeSource 是否生效
    var readEXIF: Bool = true {
        didSet { defaults.set(readEXIF, forKey: UserDefaultsKeys.readEXIF) }
    }

    /// 导入时默认时间来源 — 3 选项 exif/createdAt/importedAt
    var defaultTimeSource: String = DefaultTimeSource.defaultValue.rawValue {
        didSet { defaults.set(defaultTimeSource, forKey: UserDefaultsKeys.defaultTimeSource) }
    }

    /// 导入时复制原图；false 时只在数据库引用原路径。
    var copyOnImport: Bool = true {
        didSet { defaults.set(copyOnImport, forKey: UserDefaultsKeys.copyOnImport) }
    }

    /// 保留原始文件路径。
    var keepOriginalPath: Bool = false {
        didSet { defaults.set(keepOriginalPath, forKey: UserDefaultsKeys.keepOriginalPath) }
    }

    /// 检测缺失文件。
    var detectMissingFiles: Bool = true {
        didSet { defaults.set(detectMissingFiles, forKey: UserDefaultsKeys.detectMissingFiles) }
    }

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
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let stored = defaults.string(forKey: UserDefaultsKeys.viewModeRaw) {
            let normalized = ViewMode(rawValue: stored)?.rawValue ?? ViewMode.grid.rawValue
            self.viewModeRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.viewModeRaw)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.showSidebar) != nil {
            self.showSidebar = defaults.bool(forKey: UserDefaultsKeys.showSidebar)
        }
        if defaults.object(forKey: UserDefaultsKeys.showDetail) != nil {
            self.showDetail = defaults.bool(forKey: UserDefaultsKeys.showDetail)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.accentColorID) {
            self.accentColorID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.trashRetentionDays) != nil {
            self.trashRetentionDays = defaults.integer(forKey: UserDefaultsKeys.trashRetentionDays)
        }
        if defaults.object(forKey: UserDefaultsKeys.appearanceMode) != nil {
            self.appearanceMode = defaults.integer(forKey: UserDefaultsKeys.appearanceMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSize) != nil {
            let stored = defaults.double(forKey: UserDefaultsKeys.thumbnailSize)
            let normalized = SettingsMigrationPolicy.normalizedThumbnailSize(stored)
            self.thumbnailSize = normalized
            if !stored.isFinite || normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailSize)
            }
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sidebarSelection) {
            self.sidebarSelection = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sortOption) {
            let normalized = SortOption(rawValue: stored)?.rawValue ?? SortOption.defaultValue.rawValue
            self.sortOption = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.sortOption)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.sidebarColumnWidth) != nil {
            self.sidebarColumnWidth = defaults.double(forKey: UserDefaultsKeys.sidebarColumnWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.filterInspectorWidth) != nil {
            self.filterInspectorWidth = defaults.double(forKey: UserDefaultsKeys.filterInspectorWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.detailColumnWidth) != nil {
            self.detailColumnWidth = defaults.double(forKey: UserDefaultsKeys.detailColumnWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoDeduplicate) != nil {
            self.autoDeduplicate = defaults.bool(forKey: UserDefaultsKeys.autoDeduplicate)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoGenerateThumbnails) != nil {
            self.autoGenerateThumbnails = defaults.bool(forKey: UserDefaultsKeys.autoGenerateThumbnails)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultExportFormat) {
            self.defaultExportFormat = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.defaultExportQuality) != nil {
            self.defaultExportQuality = defaults.double(forKey: UserDefaultsKeys.defaultExportQuality)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.scrollAnchorPhotoID), !stored.isEmpty {
            self.scrollAnchorPhotoID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.legacyMigrationFailed) != nil {
            self.legacyMigrationFailed = defaults.bool(forKey: UserDefaultsKeys.legacyMigrationFailed)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.language) {
            self.language = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.fontScale) {
            self.fontScale = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.lastSettingsCategory) {
            let normalized = SettingsCategory.normalized(rawValue: stored).rawValue
            self.lastSettingsCategory = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.lastSettingsCategory)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.showsAdvancedSettings) != nil {
            self.showsAdvancedSettings = defaults.bool(forKey: UserDefaultsKeys.showsAdvancedSettings)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.importLocationResolvedPath), !stored.isEmpty {
            self.importLocationResolvedPath = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultImportLocation), !stored.isEmpty {
            self.defaultImportLocation = stored
        }
        if let stored = defaults.data(forKey: UserDefaultsKeys.importLocationBookmark) {
            self.importLocationBookmark = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSpacing) != nil {
            self.thumbnailSpacing = defaults.double(forKey: UserDefaultsKeys.thumbnailSpacing)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCornerRadius) != nil {
            self.thumbnailCornerRadius = defaults.double(forKey: UserDefaultsKeys.thumbnailCornerRadius)
        }
        if defaults.object(forKey: UserDefaultsKeys.showFilename) != nil {
            self.showFilename = defaults.bool(forKey: UserDefaultsKeys.showFilename)
        }
        if defaults.object(forKey: UserDefaultsKeys.showKindBadges) != nil {
            self.showKindBadges = defaults.bool(forKey: UserDefaultsKeys.showKindBadges)
        }
        if defaults.object(forKey: UserDefaultsKeys.showImageKindBadges) != nil {
            self.showImageKindBadges = defaults.bool(forKey: UserDefaultsKeys.showImageKindBadges)
        }
        if defaults.object(forKey: UserDefaultsKeys.asyncThumbnailCache) != nil {
            self.asyncThumbnailCache = defaults.bool(forKey: UserDefaultsKeys.asyncThumbnailCache)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCacheQuality) != nil {
            let stored = defaults.integer(forKey: UserDefaultsKeys.thumbnailCacheQuality)
            let normalized = ThumbnailCacheQuality(rawValue: stored)?.rawValue ?? ThumbnailCacheQuality.defaultValue.rawValue
            self.thumbnailCacheQuality = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailCacheQuality)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.readEXIF) != nil {
            self.readEXIF = defaults.bool(forKey: UserDefaultsKeys.readEXIF)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultTimeSource) {
            let normalized = DefaultTimeSource(rawValue: stored)?.rawValue ?? DefaultTimeSource.defaultValue.rawValue
            self.defaultTimeSource = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.defaultTimeSource)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.copyOnImport) != nil {
            self.copyOnImport = defaults.bool(forKey: UserDefaultsKeys.copyOnImport)
        }
        if defaults.object(forKey: UserDefaultsKeys.keepOriginalPath) != nil {
            self.keepOriginalPath = defaults.bool(forKey: UserDefaultsKeys.keepOriginalPath)
        }
        if defaults.object(forKey: UserDefaultsKeys.detectMissingFiles) != nil {
            self.detectMissingFiles = defaults.bool(forKey: UserDefaultsKeys.detectMissingFiles)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.albumSortMode) {
            let normalized = AlbumSortMode(rawValue: stored)?.rawValue ?? AlbumSortMode.manual.rawValue
            self.albumSortMode = normalized
            if normalized != stored { defaults.set(normalized, forKey: UserDefaultsKeys.albumSortMode) }
        }
        if let stored = defaults.stringArray(forKey: UserDefaultsKeys.albumPinnedIDs) {
            self.albumPinnedIDs = stored
        }
        if let stored = defaults.dictionary(forKey: UserDefaultsKeys.albumCoverPhotoIDs) as? [String: String] {
            self.albumCoverPhotoIDs = stored
        }
        self.albumFolderStateData = defaults.data(forKey: UserDefaultsKeys.albumFolderStateData)

        if defaults.object(forKey: UserDefaultsKeys.viewerFilmstripVisible) != nil {
            self.viewerFilmstripVisible = defaults.bool(forKey: UserDefaultsKeys.viewerFilmstripVisible)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.viewerFilmstripDensity) {
            let normalized = FilmstripDensity(rawValue: stored)?.rawValue ?? FilmstripDensity.defaultValue.rawValue
            self.viewerFilmstripDensityRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.viewerFilmstripDensity)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.viewerStartsFocused) != nil {
            self.viewerStartsFocused = defaults.bool(forKey: UserDefaultsKeys.viewerStartsFocused)
        }
        if let stored = defaults.object(forKey: UserDefaultsKeys.slideshowInterval) as? Int {
            let normalized = SlideshowInterval(rawValue: stored)?.rawValue ?? SlideshowInterval.defaultValue.rawValue
            self.slideshowIntervalRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.slideshowInterval)
            }
        }

        SettingsMigrationPolicy.removeDeprecatedPreferences(from: defaults)

        // Legacy import-location migration: old string URL -> bookmark data.
        if importLocationBookmark == nil,
           let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
           !legacyString.isEmpty,
           let legacyURL = URL(string: legacyString) {
            // Prefer security-scoped bookmark, then fall back to a regular bookmark for tests.
            do {
                let bookmark = try legacyURL.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                importLocationBookmark = bookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                self.defaultImportLocation = nil
                Logger.app.info("defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, security-scoped)")
            } catch {
                // Fallback: 普通 bookmark (无 .withSecurityScope)。
                do {
                    let fallbackBookmark = try legacyURL.bookmarkData(
                        options: [],
                        includingResourceValuesForKeys: nil,
                        relativeTo: nil
                    )
                    importLocationBookmark = fallbackBookmark
                    defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                    self.defaultImportLocation = nil
                    Logger.app.info("defaultImportLocation migration \(legacyString, privacy: .private) → bookmark (legacy 升级成功, 普通 fallback, 跨 launch 失效但当前 session OK)")
                } catch {
                    // 旧路径通常已失效；保留旧 string，让 ImportViewModel 下次导入时清理并提示。
                    Logger.app.warning("legacy defaultImportLocation migration \(legacyString, privacy: .private) 无法升级为 bookmark: \(String(describing: error), privacy: .private)")
                    // init() 启动期无法直接弹 toast，用 @Observable 标志位交给 ContentViewModel。
                    legacyMigrationFailed = true
                }
            }
        }
    }
}
