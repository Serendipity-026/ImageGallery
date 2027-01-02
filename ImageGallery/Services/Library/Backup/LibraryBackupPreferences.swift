//
//  LibraryBackupPreferences.swift
//  ImageGallery
//
//  Allowlist of user preferences included in library backup packages.
//

import Foundation

/// Explicit allowlist for preferences that affect library presentation and
/// import behavior. Runtime/test flags and stale migration keys are excluded.
nonisolated enum LibraryBackupPreferences {
    static let fileName = "LibrarySettings.plist"

    static let supportedKeys = [
        UserDefaultsKeys.viewModeRaw,
        UserDefaultsKeys.showSidebar,
        UserDefaultsKeys.showDetail,
        UserDefaultsKeys.accentColorID,
        UserDefaultsKeys.trashRetentionDays,
        UserDefaultsKeys.appearanceMode,
        UserDefaultsKeys.thumbnailSize,
        UserDefaultsKeys.sidebarSelection,
        UserDefaultsKeys.sortOption,
        UserDefaultsKeys.sidebarColumnWidth,
        UserDefaultsKeys.filterInspectorWidth,
        UserDefaultsKeys.detailColumnWidth,
        UserDefaultsKeys.autoDeduplicate,
        UserDefaultsKeys.autoGenerateThumbnails,
        UserDefaultsKeys.defaultExportFormat,
        UserDefaultsKeys.defaultExportQuality,
        UserDefaultsKeys.language,
        UserDefaultsKeys.fontScale,
        UserDefaultsKeys.lastSettingsCategory,
        UserDefaultsKeys.defaultImportLocation,
        UserDefaultsKeys.importLocationBookmark,
        UserDefaultsKeys.importLocationResolvedPath,
        UserDefaultsKeys.thumbnailSpacing,
        UserDefaultsKeys.thumbnailCornerRadius,
        UserDefaultsKeys.showFilename,
        UserDefaultsKeys.asyncThumbnailCache,
        UserDefaultsKeys.thumbnailCacheQuality,
        UserDefaultsKeys.readEXIF,
        UserDefaultsKeys.defaultTimeSource,
        UserDefaultsKeys.copyOnImport,
        UserDefaultsKeys.keepOriginalPath,
        UserDefaultsKeys.detectMissingFiles,
        UserDefaultsKeys.albumSortMode,
        UserDefaultsKeys.albumPinnedIDs,
        UserDefaultsKeys.albumCoverPhotoIDs,
        UserDefaultsKeys.albumFolderStateData,
        UserDefaultsKeys.viewerFilmstripVisible,
        UserDefaultsKeys.viewerFilmstripDensity,
        UserDefaultsKeys.viewerStartsFocused,
    ]

    static func encode(from defaults: UserDefaults) throws -> Data {
        var values: [String: Any] = [:]
        for key in supportedKeys {
            if let value = defaults.object(forKey: key) { values[key] = value }
        }
        return try PropertyListSerialization.data(
            fromPropertyList: values,
            format: .binary,
            options: 0
        )
    }

    static func apply(_ data: Data, to defaults: UserDefaults) throws {
        guard
            let values = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [String: Any],
            Set(values.keys).isSubset(of: Set(supportedKeys))
        else {
            throw LibraryBackupService.ServiceError.invalidPackage
        }
        for key in supportedKeys { defaults.removeObject(forKey: key) }
        for (key, value) in values { defaults.set(value, forKey: key) }
    }
}
