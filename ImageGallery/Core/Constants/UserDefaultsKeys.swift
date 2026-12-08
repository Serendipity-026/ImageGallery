//
//  UserDefaultsKeys.swift
//  ImageGallery
//
//  UserDefaults keys 集中化，避免 key 字符串散落在多个调用点。
//
//  约束 (与项目 0-dep + @MainActor + @Observable 一致):
//   - enum (无 case) + static let 不可变 String —— 编译期类型安全
//   - 不引入新依赖
//   - 不破坏现有 @AppStorage 调用方 (ContentView 等仍用字符串, 这是 SwiftUI 限制)
//
//  分组:
//   - Settings      (22 keys, 从 Settings.swift 迁来)
//   - Recent photos (1 key, 从 RecentPhotosStore 迁来)
//
//  已废弃 (保留作为注释, 防误用):
//   - "hasSeenOnboarding" — 不再读写，老 key 变 orphan
//

import Foundation

/// UserDefaults key 集中化。
nonisolated enum UserDefaultsKeys {
    // MARK: - Settings
    static let viewModeRaw           = "viewModeRaw"
    static let showSidebar           = "showSidebar"
    // UserSettingsTests 仍使用这个 key。
    static let showDetail            = "showDetail"
    static let accentColorID         = "accentColorID"
    static let trashRetentionDays    = "trashRetentionDays"
    static let appearanceMode        = "appearanceMode"
    static let thumbnailSize         = "thumbnailSize"
    static let sidebarSelection      = "sidebarSelection"
    static let sortOption            = "sortOption"
    // Deprecated by NP-302. ViewMode is the sole persisted content-mode state.
    // Keep the spelling centralized so migration/cleanup code can recognize it.
    static let thumbnailLayoutMode   = "thumbnailLayoutMode"
    static let sidebarColumnWidth    = "sidebarColumnWidth"
    static let filterInspectorWidth  = "filterInspectorWidth"
    static let autoDeduplicate       = "autoDeduplicate"
    static let autoGenerateThumbnails = "autoGenerateThumbnails"
    static let defaultExportFormat   = "defaultExportFormat"
    static let defaultExportQuality  = "defaultExportQuality"
    // UserSettingsTests 仍使用这个 key。
    static let detailColumnWidth     = "detailColumnWidth"
    static let scrollAnchorPhotoID   = "scrollAnchorPhotoID"
    static let language              = "language"
    static let fontScale             = "fontScale"
    static let lastSettingsCategory  = "lastSettingsCategory"
    static let showsAdvancedSettings = "showsAdvancedSettings"
    static let defaultImportLocation = "defaultImportLocation"
    // 沙盒下绝对路径跨 launch 失效，改存 security-scoped bookmark。
    // defaultImportLocation 字段保留 deprecated，由 init() 一次性 read-then-erase 升级。
    static let importLocationBookmark = "importLocationBookmark"
    // bookmark 解析出来的实际路径，跨 launch 持久化。
    static let importLocationResolvedPath = "importLocationResolvedPath"
    // 旧路径升级失败标志位，ContentViewModel 启动时据此弹 toast。
    static let legacyMigrationFailed = "legacyMigrationFailed"

    // MARK: - 缩略图 layout
    static let thumbnailSpacing     = "thumbnailSpacing"
    static let thumbnailCornerRadius = "thumbnailCornerRadius"
    static let showFilename          = "showFilename"
    static let showKindBadges        = "showKindBadges"
    static let showImageKindBadges   = "showImageKindBadges"
    static let asyncThumbnailCache   = "asyncThumbnailCache"
    static let thumbnailCacheQuality = "thumbnailCacheQuality"

    // MARK: - 导入
    // readEXIF 控制是否读取 EXIF，并决定 defaultTimeSource 是否生效。
    static let readEXIF              = "readEXIF"
    static let defaultTimeSource     = "defaultTimeSource"

    // MARK: - 图库
    //   - copyOnImport: 导入时复制原图到 app 图库 (跟 macOS Photos 真版一致, 默认 true)
    //   - keepOriginalPath: 导入后保留原文件访问路径 (即使已复制, 默认 false)
    //   - detectMissingFiles: 启动时扫描图库检测缺失文件, 标记 (默认 true)
    static let copyOnImport          = "copyOnImport"
    static let keepOriginalPath      = "keepOriginalPath"
    static let detectMissingFiles    = "detectMissingFiles"

    // MARK: - Album presentation
    static let albumSortMode         = "albumSortMode"
    static let albumPinnedIDs        = "albumPinnedIDs"
    static let albumCoverPhotoIDs    = "albumCoverPhotoIDs"
    static let albumFolderStateData  = "albumFolderStateData"

    // MARK: - Viewer
    /// Whether the optional bottom filmstrip is visible in the photo viewer.
    /// Versioned so the filmstrip is discoverable by default for existing
    /// installs; users can still hide it with T or the Viewer More menu.
    static let viewerFilmstripVisible = "viewerFilmstripVisible.v2"
    /// Default density for the bottom filmstrip in the photo viewer.
    static let viewerFilmstripDensity = "viewerFilmstripDensity"
    /// Whether Viewer starts with its library sidebar hidden, preserving the
    /// content-first choice without changing the Library's own sidebar state.
    static let viewerStartsFocused = "viewerStartsFocused"
    /// Slideshow advance interval, stored as `SlideshowInterval.rawValue` (seconds).
    static let slideshowInterval = "slideshowInterval"

    // MARK: - Recent photos
    static let recentPhotosPaths = "recentPhotos.paths"

    // MARK: - 已知废弃 key
    /// 旧默认导入位置存的是 file:// 绝对路径。
    /// 沙盒下跨 launch 失效；一次性读出来升级成 bookmark 后清掉。
    ///   不要恢复成 active 字段; 老 key 走 migration 逻辑后即变 orphan
    static let deprecatedDefaultImportLocationString = "defaultImportLocation"
    /// 旧双击行为设置 key。预览分支移除后不再读写，老 key 保持 orphan。
    static let deprecatedDoubleClickAction = "doubleClickAction"
}
